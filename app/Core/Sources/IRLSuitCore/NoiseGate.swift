import Foundation

/// Silencia el micrófono mientras el sonido está por debajo del umbral.
public struct NoiseGate: Sendable {
    private let threshold: Float
    private let holdSamples: Int
    private let openStep: Float
    private let closeStep: Float
    private var quietSamples = 0
    private var gain: Float = 0

    public init(thresholdDB: Double, sampleRate: Double) {
        threshold = Float(pow(10, thresholdDB / 20))
        holdSamples = Int(sampleRate * 0.2)
        openStep = Float(1 / (sampleRate * 0.005))  // abre en 5 ms
        closeStep = Float(1 / (sampleRate * 0.08))  // cierra en 80 ms, sin chasquido
    }

    public mutating func process(_ samples: inout [Float]) {
        samples.withUnsafeMutableBufferPointer { process($0) }
    }

    public mutating func process(_ samples: UnsafeMutableBufferPointer<Float>) {
        for i in samples.indices {
            quietSamples = abs(samples[i]) >= threshold ? 0 : quietSamples + 1
            gain = quietSamples <= holdSamples ? min(1, gain + openStep) : max(0, gain - closeStep)
            samples[i] *= gain
        }
    }
}
