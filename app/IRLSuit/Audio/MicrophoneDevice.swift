import AVFoundation
import IRLSuitCore
import WebRTC

/// Entrega a WebRTC el sonido del micrófono, ya con ganancia y puerta de ruido.
/// IRLSuit solo envía: no reproduce nada, así que la parte de salida no hace nada.
final class MicrophoneDevice: NSObject, RTCAudioDevice, @unchecked Sendable {
    private let lock = NSLock()
    /// WebRTC cambia su memoria intermedia al cambiar de micrófono. Si en ese instante le llega sonido, la app se cierra.
    private let delivery = NSLock()
    private var delegate: RTCAudioDeviceDelegate?
    private var engine: AVAudioEngine?
    private var wantsRecording = false
    private var gain: Float = 1
    private var gateDB: Double?
    private var gate: NoiseGate?
    private var activeGateDB: Double?
    private var samples: [Float] = []
    private var pcm: [Int16] = []
    private var measured: Float = 0
    private var inputRate = 0.0
    private var lastSound = CACurrentMediaTime()
    /// Sin la sesión de audio lista no se abre el micrófono, aunque WebRTC lo pida.
    private var isHeld = true

    /// Volumen reciente tras la ganancia, de 0 a 1.
    var level: Float { lock.withLock { measured } }

    func apply(gainDB: Double, gateDB: Double?) {
        lock.withLock {
            gain = Float(pow(10, gainDB / 20))
            self.gateDB = gateDB
        }
    }

    /// Vuelve a abrir el micrófono tras una llamada o un cambio de entrada.
    func restart() {
        isHeld = false
        delegate?.dispatchAsync { [self] in
            guard wantsRecording, !isHeld else { return }
            stopEngine()
            let isOpen = startEngine()
            Diary.note("micrófono reabierto: \(isOpen), \(Int(deviceInputSampleRate)) Hz")
        }
    }

    /// Suelta el micrófono hasta el próximo `restart()`, sin cortar la transmisión.
    func pause() {
        isHeld = true
        delegate?.dispatchAsync { [self] in if isHeld { stopEngine() } }
    }

    /// Segundos seguidos sin recibir nada, o solo silencio absoluto. Un micrófono que funciona siempre da algo de ruido.
    var silence: Double { wantsRecording ? lock.withLock { CACurrentMediaTime() - lastSound } : 0 }

    func resetSilence() { lock.withLock { lastSound = CACurrentMediaTime() } }

    override init() {
        super.init()
        // iOS detiene el motor al conectar audífonos o un micrófono con otra frecuencia.
        NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: nil) { [weak self] note in
            guard let self, let changed = note.object as? AVAudioEngine, changed === self.engine else { return }
            self.restart()
        }
    }

    // MARK: - Captura

    private func startEngine() -> Bool {
        let engine = AVAudioEngine()
        var isReady = false
        // Si el micrófono cambia justo ahora, AVAudioEngine lanza una excepción en vez de dar un error.
        guarded("preparar micrófono") {
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            // Un formato vacío significa que iOS no dio el micrófono.
            guard format.sampleRate > 0, format.channelCount > 0,
                  let mono = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: format.sampleRate, channels: 1, interleaved: false) else { return }
            let rate = format.sampleRate
            let sink = AVAudioSinkNode { [weak self] time, frames, buffers in
                self?.process(time: time, frames: Int(frames), buffers: buffers, sampleRate: rate) ?? noErr
            }
            engine.attach(sink)
            engine.connect(input, to: sink, format: format.channelCount == 1 ? mono : format)
            engine.prepare()
            inputRate = rate
            isReady = true
        }
        guard isReady else { return false }
        // WebRTC ajusta su memoria antes de que llegue el primer sonido, nunca mientras llega.
        delivery.withLock { delegate?.notifyAudioInputParametersChange() }
        var isRunning = false
        guarded("abrir micrófono") { isRunning = (try? engine.start()) != nil }
        guard isRunning else { return false }
        self.engine = engine
        return true
    }

    private func stopEngine() {
        if let engine { guarded("cerrar micrófono") { engine.stop() } }
        engine = nil
        lock.withLock { measured = 0 }
    }

    /// Corre en el hilo de audio, unas cien veces por segundo.
    private func process(time: UnsafePointer<AudioTimeStamp>, frames: Int, buffers: UnsafePointer<AudioBufferList>, sampleRate: Double) -> OSStatus {
        let channels = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: buffers))
        let (delegate, gain, gateDB) = lock.withLock { (self.delegate, self.gain, self.gateDB) }
        guard frames > 0, !channels.isEmpty, let delegate else { return noErr }
        if samples.count != frames {
            samples = [Float](repeating: 0, count: frames)
            pcm = [Int16](repeating: 0, count: frames)
        }
        // Mezcla a un canal: los micrófonos USB suelen llegar en estéreo.
        let scale = 1 / Float(channels.count)
        for i in 0..<frames { samples[i] = 0 }
        for channel in channels {
            guard let data = channel.mData?.assumingMemoryBound(to: Float.self) else { continue }
            for i in 0..<frames { samples[i] += data[i] * scale }
        }
        if samples.contains(where: { $0 != 0 }) { resetSilence() }
        for i in 0..<frames { samples[i] *= gain }
        // La puerta solo se toca en este hilo.
        if gateDB != activeGateDB {
            activeGateDB = gateDB
            gate = gateDB.map { NoiseGate(thresholdDB: $0, sampleRate: sampleRate) }
        }
        gate?.process(&samples)
        var peak: Float = 0
        for i in 0..<frames {
            let value = min(max(samples[i], -1), 1)
            peak = max(peak, abs(value))
            pcm[i] = Int16(value * 32767)
        }
        // Baja poco a poco para que el medidor no parpadee.
        lock.withLock { measured = max(peak, measured * 0.9) }

        // Perder diez milisegundos mientras cambia el micrófono no se nota.
        guard delivery.try() else { return noErr }
        defer { delivery.unlock() }
        var flags = AudioUnitRenderActionFlags()
        return pcm.withUnsafeMutableBytes { bytes in
            var list = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(
                mNumberChannels: 1, mDataByteSize: UInt32(bytes.count), mData: bytes.baseAddress))
            return delegate.deliverRecordedData(&flags, time, 0, UInt32(frames), &list, nil, nil)
        }
    }

    // MARK: - RTCAudioDevice

    private var session: AVAudioSession { .sharedInstance() }
    /// Nunca cero: con datos incompletos WebRTC no prepara su memoria y el primer sonido cerraría la app.
    var deviceInputSampleRate: Double { inputRate > 0 ? inputRate : max(session.sampleRate, 0) > 0 ? session.sampleRate : 48000 }
    var inputIOBufferDuration: TimeInterval { session.ioBufferDuration > 0 ? session.ioBufferDuration : 0.01 }
    var inputNumberOfChannels: Int { 1 }
    var inputLatency: TimeInterval { session.inputLatency }
    var deviceOutputSampleRate: Double { session.sampleRate > 0 ? session.sampleRate : 48000 }
    var outputIOBufferDuration: TimeInterval { inputIOBufferDuration }
    var outputNumberOfChannels: Int { 1 }
    var outputLatency: TimeInterval { session.outputLatency }

    var isInitialized: Bool { delegate != nil }
    func initialize(with delegate: RTCAudioDeviceDelegate) -> Bool { lock.withLock { self.delegate = delegate }; return true }
    func terminateDevice() -> Bool { wantsRecording = false; stopEngine(); lock.withLock { delegate = nil }; return true }

    private(set) var isPlayoutInitialized = false
    private(set) var isPlaying = false
    func initializePlayout() -> Bool { isPlayoutInitialized = true; return true }
    func startPlayout() -> Bool { isPlaying = true; return true }
    func stopPlayout() -> Bool { isPlaying = false; isPlayoutInitialized = false; return true }

    private(set) var isRecordingInitialized = false
    var isRecording: Bool { wantsRecording }
    func initializeRecording() -> Bool { isRecordingInitialized = true; return true }

    func startRecording() -> Bool {
        wantsRecording = true
        resetSilence()
        // Si iOS aún no da el micrófono, `restart()` lo abre después; el envío no se detiene.
        if engine == nil, !isHeld { _ = startEngine() }
        return true
    }

    func stopRecording() -> Bool {
        wantsRecording = false
        isRecordingInitialized = false
        stopEngine()
        return true
    }
}
