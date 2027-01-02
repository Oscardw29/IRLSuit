/// Cuándo repetir el último fotograma mientras una cámara arranca.
public enum FrameRepeat {
    private static let gap = 0.25
    private static let limit = 3.0

    /// Pasados unos segundos sin cámara deja de repetir: es mejor un fade en OBS que una foto fija.
    public static func isNeeded(now: Double, lastCamera: Double, lastSent: Double) -> Bool {
        now - lastSent > gap && now - lastCamera < limit
    }
}
