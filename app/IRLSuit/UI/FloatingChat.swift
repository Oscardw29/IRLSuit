import IRLSuitCore
import SwiftUI

/// El círculo del chat. Se toca, se arrastra a un borde o se mantiene presionado para sacar las otras pestañas.
struct FloatingChat: View {
    let size: CGSize
    /// Zona donde puede descansar.
    let area: CGRect
    let bubble: CGRect?
    @Binding var spot: FloatingSpot
    let others: [Panel]
    let toggle: () -> Void
    let open: (Panel) -> Void

    @State private var finger: CGPoint?
    @State private var isFanned: Bool
    @State private var picked: Int?

    init(size: CGSize, area: CGRect, bubble: CGRect?, spot: Binding<FloatingSpot>, others: [Panel], toggle: @escaping () -> Void, open: @escaping (Panel) -> Void) {
        self.size = size
        self.area = area
        self.bubble = bubble
        _spot = spot
        self.others = others
        self.toggle = toggle
        self.open = open
        _isFanned = State(initialValue: Demo.showsFan)
    }

    var body: some View {
        let center = finger ?? spot.center(in: area, avoiding: bubble)
        let fan = FanLayout(center: center, size: size, count: others.count)
        ZStack {
            Color.black.opacity(isFanned ? 0.35 : 0)
                .onTapGesture { isFanned = false }
                .allowsHitTesting(isFanned)
                .accessibilityHidden(true)
                .animation(.smooth(duration: 0.25), value: isFanned)
            // Nacen debajo del círculo y vuelven a él.
            ForEach(Array(others.enumerated()), id: \.element.id) { index, panel in
                item(panel, isPicked: index == picked)
                    .scaleEffect(isFanned ? 1 : 0.4)
                    .opacity(isFanned ? 1 : 0)
                    .position(isFanned ? fan.points[index] : center)
                    .animation(.spring(duration: 0.4, bounce: 0.25).delay(isFanned ? Double(index) * 0.035 : 0), value: isFanned)
                    .allowsHitTesting(isFanned)
                    .accessibilityHidden(!isFanned)
            }
            circle.position(center)
        }
        .animation(.spring(duration: 0.45, bounce: 0.2), value: bubble)
    }

    private var circle: some View {
        Image(systemName: "bubble.left.fill").font(.system(size: 23, weight: .medium))
            .foregroundStyle(bubble == nil ? .white : .black)
            .frame(width: FloatingSpot.diameter, height: FloatingSpot.diameter)
            .background {
                if bubble == nil { Color.clear.darkGlass(.circle) } else { Circle().fill(.white) }
            }
            .shadow(color: .black.opacity(0.45), radius: 12, y: 6)
            .contentShape(.circle)
            .modifier(PressGesture(space: "visor", canHold: !others.isEmpty) {
                if isFanned { isFanned = false } else { toggle() }
            } onHold: {
                picked = nil
                isFanned = true
            } onMove: { value, isHeld in
                if isHeld {
                    picked = FanLayout(center: spot.center(in: area, avoiding: bubble), size: size, count: others.count).index(at: value.location)
                } else {
                    isFanned = false
                    finger = value.location
                }
            } onRelease: { release in
                switch release {
                case .held:
                    // Sin elegir ninguna, el abanico se queda abierto para tocarlas.
                    if let picked, others.indices.contains(picked) { choose(others[picked]) }
                case .dragged, .cancelled:
                    isFanned = false
                    withAnimation(.spring(duration: 0.45, bounce: 0.25)) {
                        if let finger, release == .dragged { spot = .settle(finger, in: area) }
                        finger = nil
                    }
                }
            })
            .sensoryFeedback(.selection, trigger: picked)
            .accessibilityLabel(bubble == nil ? "Abrir chat" : "Cerrar panel")
            .accessibilityHint("Mantén presionado para ver tus otras pestañas")
            .accessibilityActions { ForEach(others) { panel in Button("Abrir \(panel.name)") { open(panel) } } }
    }

    private func item(_ panel: Panel, isPicked: Bool) -> some View {
        Button { choose(panel) } label: {
            Image(systemName: panel.symbol).font(.system(size: 20, weight: .medium)).foregroundStyle(.white)
                .frame(width: FanLayout.itemSize, height: FanLayout.itemSize)
                .background { if isPicked { Circle().fill(.accentFill) } else { Color.clear.darkGlass(.circle) } }
                .overlay(alignment: .bottom) {
                    Text(panel.name).font(.caption.weight(.semibold)).foregroundStyle(.white).fixedSize()
                        .shadow(color: .black, radius: 4).offset(y: 20)
                }
                .contentShape(.circle)
        }
        .buttonStyle(PressableStyle())
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func choose(_ panel: Panel) {
        isFanned = false
        picked = nil
        open(panel)
    }
}
