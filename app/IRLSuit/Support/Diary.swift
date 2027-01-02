import Foundation
import MetricKit
import os
import UIKit

/// Apunta lo que hace la app para saber qué pasó si se cierra sola.
/// Nunca guarda enlaces, claves ni mensajes. No sale del iPhone si el usuario no lo comparte.
final class Diary: NSObject, MXMetricManagerSubscriber, @unchecked Sendable {
    static let shared = Diary()

    private let queue = DispatchQueue(label: "com.irlsuit.diary", qos: .utility)
    private let folder = URL.applicationSupportDirectory.appending(path: "Diario")
    private var log: URL { folder.appending(path: "ahora.txt") }
    private var previous: URL { folder.appending(path: "anterior.txt") }
    private let stamp: DateFormatter = {
        let format = DateFormatter()
        format.dateFormat = "dd HH:mm:ss.SSS"
        return format
    }()

    /// Apuntes de la vez anterior, si la app se cerró sin que nadie la cerrara.
    private(set) var unexpectedEnd: URL?

    static func note(_ text: String) { shared.add(text) }

    func start() {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let wasOpen = UserDefaults.standard.bool(forKey: "enUso")
        try? FileManager.default.removeItem(at: previous)
        try? FileManager.default.moveItem(at: log, to: previous)
        if wasOpen, FileManager.default.fileExists(atPath: previous.path) { unexpectedEnd = previous }

        let info = Bundle.main.infoDictionary
        add("IRLSuit \(info?["CFBundleShortVersionString"] ?? "?") · \(Self.model) · iOS \(ProcessInfo.processInfo.operatingSystemVersionString)")
        MXMetricManager.shared.add(self)
        NSSetUncaughtExceptionHandler { exception in
            Diary.shared.writeNow("EXCEPCIÓN \(exception.name.rawValue): \(exception.reason ?? "")\n" + exception.callStackSymbols.prefix(24).joined(separator: "\n"))
        }
        let center = NotificationCenter.default
        center.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { _ in
            Diary.note("aviso de memoria, quedan \(os_proc_available_memory() / 1_048_576) MB")
        }
        center.addObserver(forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: nil) { _ in
            Diary.note("temperatura \(ProcessInfo.processInfo.thermalState.rawValue)")
        }
    }

    /// Solo cuenta como cierre inesperado si la app estaba a la vista.
    func sceneChanged(isVisible: Bool) {
        UserDefaults.standard.set(isVisible, forKey: "enUso")
        add(isVisible ? "a la vista" : "en segundo plano")
    }

    /// Un solo archivo con los apuntes y lo que iOS haya contado del cierre.
    func report() -> URL? {
        guard let unexpectedEnd else { return nil }
        var text = (try? String(contentsOf: unexpectedEnd, encoding: .utf8)) ?? ""
        let extras = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for file in extras where file.pathExtension == "json" {
            text += "\n\n== \(file.lastPathComponent)\n" + ((try? String(contentsOf: file, encoding: .utf8)) ?? "")
        }
        let url = URL.temporaryDirectory.appending(path: "IRLSuit-informe.txt")
        return (try? text.write(to: url, atomically: true, encoding: .utf8)).map { url }
    }

    func forgetUnexpectedEnd() { unexpectedEnd = nil }

    private func line(_ text: String) -> Data { Data("\(stamp.string(from: .now)) \(text)\n".utf8) }

    private func add(_ text: String) { queue.async { [self] in append(line(text)) } }

    private func writeNow(_ text: String) { append(line(text)) }

    private func append(_ data: Data) {
        if let handle = try? FileHandle(forWritingTo: log) {
            defer { try? handle.close() }
            let size = (try? handle.seekToEnd()) ?? 0
            // Una transmisión larga no debe llenar el iPhone.
            if size < 400_000 { try? handle.write(contentsOf: data) }
        } else {
            try? data.write(to: log)
        }
    }

    // MARK: - Informes de iOS

    func didReceive(_ payloads: [MXMetricPayload]) {}

    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        for payload in payloads where payload.crashDiagnostics?.isEmpty == false || payload.hangDiagnostics?.isEmpty == false {
            let name = "ios-\(Int(payload.timeStampEnd.timeIntervalSince1970)).json"
            queue.async { [self] in try? payload.jsonRepresentation().prefix(600_000).write(to: folder.appending(path: name)) }
        }
    }

    private static let model: String = {
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of: &info.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }()
}

/// Hace algo que podría lanzar una excepción sin que cierre la app.
@discardableResult
func guarded(_ what: String, _ work: () -> Void) -> Bool {
    guard let reason = Guarded.run(work) else { return true }
    Diary.note("\(what) falló: \(reason)")
    return false
}
