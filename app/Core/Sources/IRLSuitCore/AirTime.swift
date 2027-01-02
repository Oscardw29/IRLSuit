/// Una duración partida para mostrar los segundos más apagados: «1:24» y «:09».
public struct AirTime: Equatable, Sendable {
    public let main: String
    public let seconds: String
    public var text: String { main + seconds }

    public init(_ duration: Double) {
        let total = Int(max(0, duration))
        let (hours, minutes) = (total / 3600, total / 60 % 60)
        func pad(_ value: Int) -> String { value < 10 ? "0\(value)" : "\(value)" }
        main = hours > 0 ? "\(hours):\(pad(minutes))" : "\(minutes)"
        seconds = ":" + pad(total % 60)
    }
}
