"""Genera la fuente de AltStore (apps.json) a partir del propio IPA.

AltStore rechaza una app cuyos permisos no coincidan con los declarados, así
que todo sale del Info.plist que va dentro del IPA.
"""
import argparse
import json
import os
import plistlib
import re
import sys
import zipfile

APP_PLIST = re.compile(r"^Payload/[^/]+\.app/Info\.plist$")


def read_app_info(ipa):
    with zipfile.ZipFile(ipa) as z:
        for name in z.namelist():
            if APP_PLIST.match(name):
                return plistlib.loads(z.read(name))
    sys.exit(f"{ipa}: no hay ninguna app en Payload/")


def build_source(ipa, url, icon, date):
    info = read_app_info(ipa)
    privacy = {k: v for k, v in sorted(info.items()) if re.fullmatch(r"NS\w+UsageDescription", k)}
    return {
        "name": "IRLSuit",
        "apps": [{
            "name": info["CFBundleDisplayName"],
            "bundleIdentifier": info["CFBundleIdentifier"],
            "developerName": "IRLSuit",
            "localizedDescription": "App de pruebas de la fase 0 de IRLSuit.",
            "iconURL": icon,
            "appPermissions": {"entitlements": [], "privacy": privacy},
            "versions": [{
                "version": info["CFBundleShortVersionString"],
                "buildVersion": info["CFBundleVersion"],
                "date": date,
                "downloadURL": url,
                "size": os.path.getsize(ipa),
                "minOSVersion": info["MinimumOSVersion"],
            }],
        }],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("ipa", "url", "icon", "date", "out"):
        parser.add_argument(f"--{name}", required=True)
    args = parser.parse_args()
    source = build_source(args.ipa, args.url, args.icon, args.date)
    with open(args.out, "w", encoding="utf-8") as f:
        json.dump(source, f, ensure_ascii=False, indent=2)


if __name__ == "__main__":
    main()
