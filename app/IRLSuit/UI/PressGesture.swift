import IRLSuitCore
import SwiftUI

extension EnvironmentValues {
    /// Controles solo con ícono, para cuando la cámara comparte pantalla.
    @Entry var usesCompactActions = false
}

/// Tocar, arrastrar o mantener presionado sobre la misma pieza.
struct PressGesture: ViewModifier {
    let space: String
    /// Deslizar sin esperar también cuenta como mantener presionado.
    var slidingHolds = false
    let onTap: () -> Void
    var onHold: () -> Void = {}
    /// Movimiento del dedo; `isHeld` dice si se mantuvo presionado.
    var onMove: (DragGesture.Value, _ isHeld: Bool) -> Void = { _, _ in }
    var onRelease: (_ isHeld: Bool) -> Void = { _ in }

    @State private var press = Press()
    @State private var hold: Task<Void, Never>?
    @State private var holds = 0
    @GestureState private var isTouching = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(press.isDown ? 0.92 : 1)
            .animation(.snappy(duration: 0.2), value: press.isDown)
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named(space))
                .updating($isTouching) { _, state, _ in state = true }
                .onChanged(moved)
                .onEnded { _ in finish(isCancelled: false) })
            .onChange(of: isTouching) {
                // iOS puede quitar el toque sin avisar, por ejemplo al entrar una llamada.
                guard !isTouching else { return }
                Task { @MainActor in if press.isDown { finish(isCancelled: true) } }
            }
            .sensoryFeedback(.impact(weight: .medium), trigger: holds)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, onTap)
    }

    private var isHeld: Bool { press.isHolding || (slidingHolds && press.isDragging) }

    private func moved(_ value: DragGesture.Value) {
        if !press.isDown {
            press.begin()
            hold = Task { @MainActor in
                try? await Task.sleep(for: .seconds(Press.holdDelay))
                if !Task.isCancelled, press.holdElapsed() { began() }
            }
        }
        if press.move(distance: hypot(value.translation.width, value.translation.height)) {
            hold?.cancel()
            if slidingHolds { began() }
        }
        if press.isDragging || press.isHolding { onMove(value, isHeld) }
    }

    private func began() {
        holds += 1
        onHold()
    }

    private func finish(isCancelled: Bool) {
        hold?.cancel()
        let wasHeld = isHeld
        switch press.end() {
        case .none: break
        case .tap: if !isCancelled { onTap() }
        case .drag, .hold: onRelease(wasHeld)
        }
    }
}
