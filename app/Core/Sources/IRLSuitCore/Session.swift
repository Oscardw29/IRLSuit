import Foundation

/// Una transmisión guardada con toda su configuración. La clave del enlace vive en el llavero.
public struct Session: Identifiable, Equatable, Sendable, Codable {
    public var id = UUID()
    public var name: String
    public var link = LinkIDs.random()
    public var video = VideoSettings()
    public var cameras = CameraPair()
    /// Ajustes de cada cámara por su identificador.
    public var cameraSettings: [String: CameraSettings] = [:]
    public var audio = AudioSettings()
    /// Conserva la relación de aspecto aunque se gire el teléfono.
    public var lockAspect = false
    /// Forma que se conserva cuando `lockAspect` está activo.
    public var lockedPortrait = false
    public var fadeMilliseconds = 500
    public var lastUsed = Date(timeIntervalSince1970: 0)
    /// Segundos al aire de la última transmisión que llegó a OBS; `nil` si aún no hubo ninguna.
    public var lastDuration: Double?
    /// El primero es siempre el chat.
    public var panels = [Panel(name: "Chat")]
    /// Parte de la pantalla que ocupa el panel en pantalla dividida.
    public var splitRatio = 0.5
    public var chatSpot = FloatingSpot()
    /// El chat va sobre la cámara, sin fondo.
    public var isChatTransparent = false
    public var guides = Guides()

    public init(name: String) { self.name = name }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        link = try c.decode(LinkIDs.self, forKey: .link)
        video = try c.value(.video, or: video)
        cameras = try c.value(.cameras, or: cameras)
        cameraSettings = try c.value(.cameraSettings, or: cameraSettings)
        audio = try c.value(.audio, or: audio)
        lockAspect = try c.value(.lockAspect, or: lockAspect)
        lockedPortrait = try c.value(.lockedPortrait, or: lockedPortrait)
        fadeMilliseconds = try c.value(.fadeMilliseconds, or: fadeMilliseconds)
        lastUsed = try c.value(.lastUsed, or: lastUsed)
        lastDuration = try c.decodeIfPresent(Double.self, forKey: .lastDuration)
        panels = try c.value(.panels, or: panels)
        if panels.isEmpty { panels = [Panel(name: "Chat")] }
        splitRatio = try c.value(.splitRatio, or: splitRatio)
        chatSpot = try c.value(.chatSpot, or: chatSpot)
        isChatTransparent = try c.value(.isChatTransparent, or: isChatTransparent)
        guides = try c.value(.guides, or: guides)
    }
}

public enum Resolution: String, Codable, CaseIterable, Sendable {
    case p720, p1080, p2160

    /// Lado corto de la imagen, en píxeles.
    public var shortSide: Int {
        switch self {
        case .p720: 720
        case .p1080: 1080
        case .p2160: 2160
        }
    }
}

public struct VideoSettings: Equatable, Sendable, Codable {
    /// Qué cuidar cuando la red no alcanza.
    public enum Priority: String, Codable, CaseIterable, Sendable { case smooth, sharp }

    public var resolution: Resolution
    public var fps: Int
    /// Tope elegido por el usuario; `nil` es automático.
    public var maxKbps: Int?
    public var priority: Priority
    public var stabilization: Bool

    public init(resolution: Resolution = .p1080, fps: Int = 30, maxKbps: Int? = nil,
                priority: Priority = .smooth, stabilization: Bool = true) {
        self.resolution = resolution
        self.fps = fps
        self.maxKbps = maxKbps
        self.priority = priority
        self.stabilization = stabilization
    }

    public init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        resolution = try c.value(.resolution, or: resolution)
        fps = try c.value(.fps, or: fps)
        maxKbps = try c.decodeIfPresent(Int.self, forKey: .maxKbps)
        priority = try c.value(.priority, or: priority)
        stabilization = try c.value(.stabilization, or: stabilization)
    }
}

/// Las dos cámaras entre las que alterna el botón de intercambiar.
public struct CameraPair: Equatable, Sendable, Codable {
    public var a: String?
    public var b: String?
    public init(a: String? = nil, b: String? = nil) { self.a = a; self.b = b }
}

/// Ajustes manuales de una cámara. `nil` significa automático.
public struct CameraSettings: Equatable, Sendable, Codable {
    /// Aumento que ve el usuario; `nil` es el natural del lente.
    public var zoom: Double?
    public var iso: Double?
    /// Tiempo de exposición en segundos.
    public var exposure: Double?
    /// Posición del lente, de 0 (cerca) a 1 (lejos).
    public var focus: Double?
    /// Temperatura de color en kelvin.
    public var whiteBalance: Double?
    /// Preset en uso. Mientras lo hay, ISO, exposición y balance los lleva él.
    public var preset: CameraPreset?

    public init(zoom: Double? = nil, iso: Double? = nil, exposure: Double? = nil, focus: Double? = nil, whiteBalance: Double? = nil, preset: CameraPreset? = nil) {
        self.zoom = zoom
        self.iso = iso
        self.exposure = exposure
        self.focus = focus
        self.whiteBalance = whiteBalance
        self.preset = preset
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        zoom = try c.decodeIfPresent(Double.self, forKey: .zoom)
        iso = try c.decodeIfPresent(Double.self, forKey: .iso)
        exposure = try c.decodeIfPresent(Double.self, forKey: .exposure)
        focus = try c.decodeIfPresent(Double.self, forKey: .focus)
        whiteBalance = try c.decodeIfPresent(Double.self, forKey: .whiteBalance)
        // Un preset de una versión futura no debe impedir abrir la sesión.
        preset = (try? c.decodeIfPresent(String.self, forKey: .preset)).flatMap { $0 }.flatMap(CameraPreset.init)
    }
}

public struct AudioSettings: Equatable, Sendable, Codable {
    public enum Latency: String, Codable, CaseIterable, Sendable {
        case low, balanced, stable

        /// Espera en la página de OBS: más aguanta mejor una red mala.
        public var bufferMilliseconds: Int {
            switch self {
            case .low: 0
            case .balanced: 200
            case .stable: 800
            }
        }
    }

    /// Entrada elegida; `nil` es la que decida iOS.
    public var inputID: String?
    public var gainDB = 0.0
    public var noiseSuppression = true
    public var echoCancellation = true
    /// Umbral de la puerta de ruido; `nil` es apagada.
    public var gateDB: Double?
    public var sampleRate = 48000
    public var latency = Latency.balanced

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        inputID = try c.decodeIfPresent(String.self, forKey: .inputID)
        gainDB = try c.value(.gainDB, or: gainDB)
        noiseSuppression = try c.value(.noiseSuppression, or: noiseSuppression)
        echoCancellation = try c.value(.echoCancellation, or: echoCancellation)
        gateDB = try c.decodeIfPresent(Double.self, forKey: .gateDB)
        sampleRate = try c.value(.sampleRate, or: sampleRate)
        latency = try c.value(.latency, or: latency)
    }
}

extension KeyedDecodingContainer {
    /// Un campo que no existía cuando se guardó el archivo toma su valor inicial.
    func value<T: Decodable>(_ key: Key, or initial: T) throws -> T {
        try decodeIfPresent(T.self, forKey: key) ?? initial
    }
}
