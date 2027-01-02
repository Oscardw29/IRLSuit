import CoreImage
import CoreVideo
import UIKit

/// Portada de cada sesión: su último fotograma. Se queda en el iPhone.
enum Covers {
    private static let folder = URL.applicationSupportDirectory.appending(path: "Portadas")
    private static func file(_ id: UUID) -> URL { folder.appending(path: "\(id.uuidString).jpg") }

    static func save(_ buffer: CVPixelBuffer?, for id: UUID) {
        guard let buffer else { return }
        let image = CIImage(cvPixelBuffer: buffer)
        nonisolated(unsafe) let source = image
        Task.detached(priority: .utility) {
            let scale = 1100 / max(source.extent.width, 1)
            let small = source.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let data = CIContext().jpegRepresentation(of: small, colorSpace: space, options: [:]) else { return }
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try? data.write(to: file(id), options: .atomic)
        }
    }

    static func load(_ id: UUID) async -> UIImage? {
        await Task.detached(priority: .userInitiated) { UIImage(contentsOfFile: file(id).path)?.preparingForDisplay() }.value
    }

    static func delete(_ id: UUID) { try? FileManager.default.removeItem(at: file(id)) }

    /// Un paisaje por sesión mientras no haya transmitido, sin repetir el de la tarjeta de encima.
    static func placeholders(_ ids: [UUID]) -> [UUID: String] {
        let names = ["PaisajeNieve", "PaisajeColinas", "PaisajeDunas2"]
        var chosen: [UUID: String] = [:]
        var last = -1
        for id in ids {
            var index = Int(id.uuid.0) % names.count
            if index == last { index = (index + 1) % names.count }
            chosen[id] = names[index]
            last = index
        }
        return chosen
    }
}
