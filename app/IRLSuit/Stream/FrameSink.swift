import AVFoundation
import IRLSuitCore
import WebRTC

/// Reparte cada fotograma entre el visor y el envío. Se llama desde la cola de la cámara.
final class FrameSink: @unchecked Sendable {
    let preview = AVSampleBufferDisplayLayer()

    /// Avisa cuando cambia la forma de la imagen.
    var onAspect: (@Sendable (Double) -> Void)?
    private var aspect = 0.0

    private let lock = NSLock()
    private var source: RTCVideoSource?
    private var capturer: RTCVideoCapturer?
    private var isSending = true
    private var lastBuffer: CVPixelBuffer?
    private var lastSent: CFTimeInterval = 0
    private var lastCamera: CFTimeInterval = 0

    init() { preview.videoGravity = .resizeAspect }

    func connect(_ source: RTCVideoSource?) {
        lock.withLock {
            self.source = source
            capturer = source.map { RTCVideoCapturer(delegate: $0) }
        }
    }

    /// Con la cámara apagada no se envía nada; una pista apagada mandaría cuadros negros.
    func setSending(_ on: Bool) { lock.withLock { isSending = on } }

    func push(_ buffer: CVPixelBuffer, time: CMTime) {
        lock.withLock { lastCamera = CACurrentMediaTime() }
        let new = Double(CVPixelBufferGetWidth(buffer)) / Double(CVPixelBufferGetHeight(buffer))
        if new != aspect { aspect = new; onAspect?(new) }
        show(buffer, time: time)
        send(buffer)
    }

    /// Repite el último fotograma unos segundos mientras la cámara nueva arranca, para que OBS no lo tome por un corte.
    func repeatLastIfStalled() {
        let stalled = lock.withLock {
            FrameRepeat.isNeeded(now: CACurrentMediaTime(), lastCamera: lastCamera, lastSent: lastSent) ? lastBuffer : nil
        }
        if let stalled { send(stalled) }
    }

    /// Último fotograma, para la portada de la sesión.
    func snapshot() -> CVPixelBuffer? { lock.withLock { lastBuffer } }

    private func send(_ buffer: CVPixelBuffer) {
        let (source, capturer) = lock.withLock {
            lastBuffer = buffer
            lastSent = CACurrentMediaTime()
            return isSending ? (self.source, self.capturer) : (nil, nil)
        }
        guard let source, let capturer else { return }
        let frame = RTCVideoFrame(buffer: RTCCVPixelBuffer(pixelBuffer: buffer), rotation: ._0,
                                  timeStampNs: Int64(CACurrentMediaTime() * 1_000_000_000))
        source.capturer(capturer, didCapture: frame)
    }

    private func show(_ buffer: CVPixelBuffer, time: CMTime) {
        var format: CMVideoFormatDescription?
        CMVideoFormatDescriptionCreateForImageBuffer(allocator: nil, imageBuffer: buffer, formatDescriptionOut: &format)
        guard let format else { return }
        var timing = CMSampleTimingInfo(duration: .invalid, presentationTimeStamp: time, decodeTimeStamp: .invalid)
        var sample: CMSampleBuffer?
        CMSampleBufferCreateReadyWithImageBuffer(allocator: nil, imageBuffer: buffer, formatDescription: format, sampleTiming: &timing, sampleBufferOut: &sample)
        guard let sample else { return }
        if let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: true) as? [NSMutableDictionary] {
            attachments.first?[kCMSampleAttachmentKey_DisplayImmediately] = true
        }
        let renderer = preview.sampleBufferRenderer
        if renderer.status == .failed { renderer.flush() }
        renderer.enqueue(sample)
    }
}
