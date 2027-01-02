import IRLSuitCore
import SwiftUI

/// Selector circular de cámaras: se gira con el dedo y la elegida queda junto a la marca.
struct CameraDial: View {
    let cameras: [CameraDescriptor]
    let insets: EdgeInsets
    let use: (String) -> Void
    let close: () -> Void

    @State private var position: Double
    @State private var dragStart: Double?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(cameras: [CameraDescriptor], current: String, insets: EdgeInsets, use: @escaping (String) -> Void, close: @escaping () -> Void) {
        self.cameras = cameras
        self.insets = insets
        self.use = use
        self.close = close
        _position = State(initialValue: Double(cameras.firstIndex { $0.id == current } ?? 0))
    }

    private var chosen: Int { DialLayout.settle(position, count: cameras.count) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            GeometryReader { space in wheel(DialLayout(size: space.size), width: space.size.width) }
                .ignoresSafeArea()
            header
        }
        .background {
            // Como al abrir ajustes: la transmisión se sigue viendo detrás.
            LinearGradient(stops: [
                .init(color: .black.opacity(0.22), location: 0), .init(color: .black.opacity(0.42), location: 0.5), .init(color: .black.opacity(0.62), location: 1),
            ], startPoint: .leading, endPoint: .trailing)
            .ignoresSafeArea()
        }
        .sensoryFeedback(.selection, trigger: chosen)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, close)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Text("Elige tu\ncámara").font(.largeTitle.bold()).tracking(-0.6).shadow(color: .black.opacity(0.6), radius: 6)
                Spacer()
                Button("Cerrar", systemImage: "xmark", action: close)
                    .buttonStyle(PressableStyle()).labelStyle(.iconOnly).font(.headline).foregroundStyle(.white)
                    .frame(width: 44, height: 44).darkGlass(.circle).contentShape(.circle)
            }
            Text("Desliza para girar").font(.subheadline).foregroundStyle(.white.opacity(0.85)).shadow(color: .black.opacity(0.6), radius: 5)
            Spacer()
            Button { if cameras.indices.contains(chosen) { use(cameras[chosen].id) } } label: {
                Text("Usar esta cámara").frame(maxWidth: 400)
            }
            .buttonStyle(MainButtonStyle())
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, 22).padding(.vertical, 10)
        .padding(insets)
    }

    private func wheel(_ dial: DialLayout, width: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            Color.clear.contentShape(.rect)
            // Una luz suave solo detrás de la elegida.
            EllipticalGradient(colors: [Color.accentRed.opacity(0.2), .clear])
                .frame(width: 320, height: 220).position(x: dial.mark.x - 50, y: dial.mark.y)
            Circle().stroke(Color(red: 1, green: 0.6, blue: 0.65), lineWidth: 1)
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0.2), .init(color: .black, location: 0.5), .init(color: .clear, location: 0.8)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(width: dial.radius * 2, height: dial.radius * 2)
                .position(dial.center)
            Capsule().fill(Color.accentRed).frame(width: 24, height: 10).position(dial.mark)
            ForEach(Array(cameras.enumerated()), id: \.element.id) { index, camera in
                Button { turn(to: index) } label: { item(camera, isChosen: index == chosen) }
                    .buttonStyle(.plain)
                    .modifier(OnDial(offset: Double(index) - position, dial: dial, width: width))
                    .accessibilityAddTraits(index == chosen ? .isSelected : [])
            }
        }
        .clipped()
        .highPriorityGesture(
            DragGesture(minimumDistance: 8)
                .onChanged { drag in
                    let start = dragStart ?? position
                    dragStart = start
                    position = min(max(start - Double(drag.translation.height) / dial.spacing, -0.3), Double(cameras.count) - 0.7)
                }
                .onEnded { drag in
                    let start = dragStart ?? position
                    dragStart = nil
                    turn(to: DialLayout.settle(start - Double(drag.predictedEndTranslation.height) / dial.spacing, count: cameras.count))
                }
        )
    }

    private func turn(to index: Int) {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.35)) { position = Double(index) }
    }

    private func item(_ camera: CameraDescriptor, isChosen: Bool) -> some View {
        HStack(spacing: 15) {
            VStack(alignment: .trailing, spacing: 1) {
                Text(camera.name).font(isChosen ? .title3.bold() : .body).foregroundStyle(isChosen ? .white : .white.opacity(0.9))
                Text(camera.detail).font(.footnote).foregroundStyle(.white.opacity(0.78))
            }
            .shadow(color: .black.opacity(0.7), radius: 4)
            Image(systemName: camera.symbol).font(.system(size: 19, weight: .medium)).foregroundStyle(.white)
                .frame(width: isChosen ? 74 : 58, height: isChosen ? 54 : 46)
                .background { if isChosen { Capsule().fill(.accentFill) } else { Capsule().fill(Color(white: 0.1).opacity(0.78)).strokeBorder(.white.opacity(0.12)) } }
        }
        .lineLimit(1)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .contentShape(.rect)
    }
}

/// Coloca una opción en el arco y la anima siguiendo la curva, no en línea recta.
private struct OnDial: ViewModifier, Animatable {
    var offset: Double
    let dial: DialLayout
    let width: CGFloat

    var animatableData: Double {
        get { offset }
        set { offset = newValue }
    }

    func body(content: Content) -> some View {
        let point = dial.point(offset: offset)
        content
            .frame(width: width, height: 60, alignment: .trailing)
            .offset(x: point.x - width, y: point.y - 30)
            .opacity(dial.opacity(offset: offset))
    }
}
