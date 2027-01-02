import IRLSuitCore
import SwiftUI

extension EnvironmentValues {
    /// Controles solo con ícono, para cuando la cámara comparte pantalla.
    @Entry var usesCompactActions = false
}

/// Tocar, arrastrar o mantener presionado sobre la misma pieza.
struct PressGesture: ViewModifier {
    enum Release { case held, dragged, cancelled }

    let space: String
    /// Deslizar sin esperar también cuenta como mantener presionado.
    var slidingHolds = false
    /// Con `false`, mantener presionado no hace nada y se puede seguir arrastrando.
    var canHold = true
    let onTap: () -> Void
    var onHold: () -> Void = {}
    /// Movimiento del dedo; `isHeld` dice si se mantuvo presionado.
    var onMove: (DragGesture.Value, _ isHeld: Bool) -> Void = { _, _ in }
    var onRelease: (Release) -> Void = { _ in }

    @State private var press = Press()
    @State private var hold: Task<Void, Never>?
    @State private var holds = 0
    @GestureState private var isTouching = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(press.isDown ? 0.92 : 1)
            .animation(.snappy(duration: 0.2), value: press.isDown)
            // La zona que se toca no se encoge con el dibujo, y sobra un poco alrededor.
            .padding(6).contentShape(.rect).padding(-6)
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named(space))
                .updating($isTouching) { _, state, _ in state = true }
                .onChanged(moved)
                .onEnded { _ in finish(isCancelled: false) })
            .onChange(of: isTouching) {
                // iOS puede quitar el toque sin avisar, por ejemplo al entrar una llamada.
                guard !isTouching else { return }
                Task { @MainActor in if press.isDown { finish(isCancelled: true) } }
            }
            .onDisappear { if press.isDown { finish(isCancelled: true) } }
            .sensoryFeedback(.impact(weight: .medium), trigger: holds)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, onTap)
    }

    private var isHeld: Bool { press.isHolding || (slidingHolds && press.isDragging) }

    private func moved(_ value: DragGesture.Value) {
        if !press.isDown {
            press.begin()
            hold = Task { @MainActor in
                try? await Task.sleep(for: .seconds(Press.holdDelay))
                if !Task.isCancelled, canHold, press.holdElapsed() { began() }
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
        case .drag, .hold: onRelease(isCancelled ? .cancelled : wasHeld ? .held : .dragged)
        }
    }
}
