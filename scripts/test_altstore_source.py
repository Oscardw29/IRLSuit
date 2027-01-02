import json
import os
import plistlib
import subprocess
import sys
import tempfile
import unittest
import zipfile

SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "altstore_source.py")

INFO = {
    "CFBundleIdentifier": "com.irlsuit.pruebas",
    "CFBundleDisplayName": "IRLSuit Pruebas",
    "CFBundleShortVersionString": "0.0.7",
    "CFBundleVersion": "7",
    "MinimumOSVersion": "26.0",
    "NSCameraUsageDescription": "Cámara",
    "NSMicrophoneUsageDescription": "Micrófono",
}


class AltStoreSourceTests(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)
        self.ipa = os.path.join(self.dir.name, "app.ipa")
        self.out = os.path.join(self.dir.name, "apps.json")

    def make_ipa(self, extra=None):
        with zipfile.ZipFile(self.ipa, "w") as z:
            z.writestr("Payload/Pruebas.app/Info.plist", plistlib.dumps(INFO, fmt=plistlib.FMT_BINARY))
            # Un framework incrustado también lleva Info.plist: no debe confundirse con el de la app.
            z.writestr("Payload/Pruebas.app/Frameworks/X.framework/Info.plist",
                       plistlib.dumps({"CFBundleIdentifier": "org.x"}))
            for name, data in (extra or {}).items():
                z.writestr(name, data)

    def run_script(self, *extra):
        return subprocess.run(
            [sys.executable, SCRIPT, "--ipa", self.ipa, "--url", "https://e.test/a.ipa",
             "--icon", "https://e.test/i.png", "--date", "2026-12-31", "--out", self.out, *extra],
            capture_output=True, text=True)

    def test_describes_the_app_from_its_own_plist(self):
        self.make_ipa()
        result = self.run_script()
        self.assertEqual(result.returncode, 0, result.stderr)
        with open(self.out, encoding="utf-8") as f:
            source = json.load(f)
        app = source["apps"][0]
        self.assertEqual(app["name"], "IRLSuit Pruebas")
        self.assertEqual(app["bundleIdentifier"], "com.irlsuit.pruebas")
        self.assertEqual(app["iconURL"], "https://e.test/i.png")
        self.assertEqual(app["appPermissions"], {"entitlements": [], "privacy": {
            "NSCameraUsageDescription": "Cámara", "NSMicrophoneUsageDescription": "Micrófono"}})
        version = app["versions"][0]
        self.assertEqual((version["version"], version["buildVersion"], version["minOSVersion"]),
                         ("0.0.7", "7", "26.0"))
        self.assertEqual(version["size"], os.path.getsize(self.ipa))
        self.assertEqual(version["downloadURL"], "https://e.test/a.ipa")
        self.assertEqual(version["date"], "2026-12-31")

    def test_other_apps_go_after_the_main_one(self):
        self.make_ipa()
        other = os.path.join(self.dir.name, "otra.json")
        with open(other, "w", encoding="utf-8") as f:
            json.dump({"name": "Otra", "bundleIdentifier": "com.otra"}, f)
        result = self.run_script("--extra", other)
        self.assertEqual(result.returncode, 0, result.stderr)
        with open(self.out, encoding="utf-8") as f:
            names = [a["name"] for a in json.load(f)["apps"]]
        self.assertEqual(names, ["IRLSuit Pruebas", "Otra"])

    def test_fails_when_the_ipa_has_no_app(self):
        with zipfile.ZipFile(self.ipa, "w") as z:
            z.writestr("otra/cosa.txt", "x")
        result = self.run_script()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Payload", result.stderr)


if __name__ == "__main__":
    unittest.main()
