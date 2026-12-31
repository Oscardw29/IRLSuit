import Foundation

/// Datos de la firma con la que AltStore instaló la app.
struct ProvisioningInfo {
    let expiration: Date

    /// `mobileprovision` es un plist en XML envuelto en una firma binaria.
    init?(mobileprovision data: Data) {
        guard let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
              let plist = try? PropertyListSerialization.propertyList(
                  from: data.subdata(in: start.lowerBound..<end.upperBound), options: [], format: nil),
              let expiration = (plist as? [String: Any])?["ExpirationDate"] as? Date
        else { return nil }
        self.expiration = expiration
    }

    /// Firma de la app en ejecución; `nil` en el simulador, que no lleva perfil.
    static var current: ProvisioningInfo? {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url) else { return nil }
        return ProvisioningInfo(mobileprovision: data)
    }
}
