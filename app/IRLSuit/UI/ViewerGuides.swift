import CoreMotion
import IRLSuitCore
import Observation
import SwiftUI

/// Cuadrícula y nivelador sobre la imagen. Solo se ven en el iPhone.
struct ViewerGuides: View {
    let guides: Guides
    /// Ancho entre alto de la imagen que se envía.
    let aspect: Double

    var body: some View {
        GeometryReader { space in
            let frame = Guides.imageFrame(aspect: aspect, in: space.size)
            ZStack {
                GridLines(grid: guides.grid).stroke(.white.opacity(0.5), lineWidth: 0.7).shadow(color: .black.opacity(0.5), radius: 1)
                if guides.showsLevel { LevelLine() }
            }
            .frame(width: frame.width, height: frame.height)
            .position(x: frame.midX, y: frame.midY)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct GridLines: Shape {
    let grid: Guides.Grid

    func path(in rect: CGRect) -> Path {
        let cuts: [CGFloat] = switch grid {
        case .none: []
        case .thirds: [1 / 3, 2 / 3]
        case .golden: [0.382, 0.618]
        case .center: [0.5]
        }
        return Path { path in
            for cut in cuts {
                path.move(to: CGPoint(x: rect.minX + rect.width * cut, y: rect.minY))
                path.addLine(to: CGPoint(x: rect.minX + rect.width * cut, y: rect.maxY))
                path.move(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * cut))
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * cut))
            }
        }
    }
}

/// Como el de la cámara del iPhone: la línea del centro sigue el horizonte y se pone amarilla al estar derecho.
private struct LevelLine: View {
    @State private var motion = LevelMonitor()

    var body: some View {
        ZStack {
            if let level = motion.level {
                let color: Color = level.isLevel ? .yellow : .white
                HStack(spacing: 84) {
                    Capsule().frame(width: 16, height: 1.5)
                    Capsule().frame(width: 16, height: 1.5)
                }
                .foregroundStyle(color)
                Capsule().fill(color).frame(width: 76, height: 1.5)
                    .rotationEffect(.degrees(level.isLevel ? 0 : -level.degrees))
            }
        }
        .shadow(color: .black.opacity(0.6), radius: 1.5)
        .animation(.linear(duration: 0.08), value: motion.level)
        .sensoryFeedback(.impact(weight: .light), trigger: motion.level?.isLevel) { old, new in old == false && new == true }
        .onAppear { motion.start() }
        .onDisappear { motion.stop() }
    }
}

@MainActor @Observable
private final class LevelMonitor {
    private(set) var level: Level?
    @ObservationIgnored private let manager = CMMotionManager()

    func start() {
        #if targetEnvironment(simulator)
        level = Level(x: 0.06, y: -0.99, z: 0)
        #endif
        guard manager.isDeviceMotionAvailable else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 30
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let gravity = motion?.gravity else { return }
            MainActor.assumeIsolated {
                let new = Level(x: gravity.x, y: gravity.y, z: gravity.z)
                if self?.level != new { self?.level = new }
            }
        }
    }

    func stop() { manager.stopDeviceMotionUpdates() }
}

/// Datos técnicos arriba a la derecha, sin fondo.
struct StreamInfo: View {
    let broadcast: Broadcast

    var body: some View {
        VStack(alignment: .trailing, spacing: 1) {
            if let health = broadcast.engine.health, broadcast.engine.isRunning {
                line("\(health.width)×\(health.height)")
                line("\(Int(health.fps.rounded())) fps", isBad: health.fps < Double(broadcast.session.video.fps) * 0.8)
                line("\(health.sentKbps.map { $0.formatted() } ?? "—") kb/s", isBad: health.limit == .network)
                line(health.codec)
                line("\(health.roundTrip) ms", isBad: health.roundTrip > 400)
                if let loss = health.lossPercent { line("\(loss.formatted(.number.precision(.fractionLength(1)))) % perdido", isBad: loss > 3) }
                switch health.limit {
                case .none: EmptyView()
                case .network: line("Frena la red", isBad: true)
                case .processor: line("Frena el iPhone", isBad: true)
                }
            } else {
                line(broadcast.session.video.label)
                line("Sin transmitir")
            }
            line("\(Int((Battery.shared.level * 100).rounded())) % batería", isBad: Battery.shared.level < 0.15)
        }
        .font(.caption2.weight(.semibold)).monospacedDigit()
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .shadow(color: .black.opacity(0.9), radius: 1.5).shadow(color: .black.opacity(0.6), radius: 4)
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
    }

    private func line(_ text: String, isBad: Bool = false) -> some View {
        Text(text).foregroundStyle(isBad ? Color.accentPink : .white)
    }
}
