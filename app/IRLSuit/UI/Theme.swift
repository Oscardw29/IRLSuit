import SwiftUI

// Reglas del diseño: negro puro, una sola luz granate arriba a la izquierda, vidrio gris
// y rojo pleno solo en la acción principal. Nada lleva contornos brillantes ni halos.

extension Color {
    static let accentRed = Color(red: 0.976, green: 0.243, blue: 0.325)
    static let accentDeep = Color(red: 0.851, green: 0.067, blue: 0.18)
    /// Rojo claro para textos e íconos pequeños, legible sobre negro.
    static let accentPink = Color(red: 1, green: 0.46, blue: 0.53)
}

extension ShapeStyle where Self == LinearGradient {
    static var accentFill: LinearGradient { LinearGradient(colors: [.accentRed, .accentDeep], startPoint: .top, endPoint: .bottom) }
    static var quietFill: LinearGradient {
        LinearGradient(colors: [.white.opacity(0.18), .white.opacity(0.09)], startPoint: .top, endPoint: .bottom)
    }
    static var cardFill: LinearGradient {
        LinearGradient(colors: [Color(white: 0.106), Color(white: 0.055)], startPoint: .top, endPoint: .bottom)
    }
    /// Luz que entra por la izquierda de una pieza y se apaga hacia la derecha.
    static var litFill: LinearGradient {
        LinearGradient(stops: [
            .init(color: Color(red: 0.49, green: 0.15, blue: 0.2), location: 0),
            .init(color: Color(red: 0.54, green: 0.19, blue: 0.235), location: 0.42),
            .init(color: Color(red: 0.54, green: 0.19, blue: 0.235).opacity(0), location: 0.78),
        ], startPoint: .leading, endPoint: .trailing)
    }
}

struct AppBackground: View {
    var body: some View {
        ZStack {
            Color.black
            GeometryReader { space in
                EllipticalGradient(colors: [Color(red: 0.24, green: 0.03, blue: 0.07), .clear], center: .init(x: 0.18, y: 0), endRadiusFraction: 1)
                    .frame(width: space.size.width, height: max(space.size.height * 0.36, 240))
            }
        }
        .ignoresSafeArea()
    }
}

extension View {
    /// Filo de un píxel que separa la pieza del fondo.
    func hairline(_ radius: CGFloat) -> some View {
        overlay { RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(.white.opacity(0.09)) }
    }

    func card() -> some View {
        background(.cardFill, in: .rect(cornerRadius: 26)).hairline(26)
    }

    /// Vidrio oscuro para lo que va encima de la cámara: se lee también con sol.
    /// El filo es gris fijo; el vidrio del sistema toma los colores de la escena y parece neón.
    func darkGlass(_ shape: some InsettableShape) -> some View {
        background {
            ZStack {
                shape.fill(.ultraThinMaterial)
                shape.fill(.black.opacity(0.38))
                shape.strokeBorder(.white.opacity(0.11))
            }
        }
    }
}

/// Una pestaña que asoma detrás de un panel con acciones. Es la pieza principal de la app.
struct TabbedPanel<Tab: View, Actions: View>: View {
    let isLit: Bool
    var isOverVideo = false
    let openTab: () -> Void
    @ViewBuilder let tab: Tab
    @ViewBuilder let actions: Actions

    private let overlap: CGFloat = 18

    var body: some View {
        VStack(spacing: -overlap) {
            Button(action: openTab) {
                tab
                    .font(.subheadline.weight(.medium)).foregroundStyle(.white)
                    .lineLimit(1).minimumScaleFactor(0.75)
                    .padding(.horizontal, 15).padding(.top, 11).padding(.bottom, 11 + overlap)
                    .background { tabBackground }
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 11)
            panel
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private var tabBackground: some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: 17, topTrailingRadius: 17, style: .continuous)
        return ZStack {
            if isOverVideo {
                shape.fill(.ultraThinMaterial)
                shape.fill(.black.opacity(0.4))
            } else {
                shape.fill(Color(red: 0.145, green: 0.1, blue: 0.11))
            }
            shape.fill(.litFill).opacity(isLit ? 1 : 0).animation(.smooth(duration: 0.6), value: isLit)
        }
    }

    @ViewBuilder private var panel: some View {
        let row = HStack(alignment: .top, spacing: 0) { actions }.padding(.horizontal, 6).padding(.top, 14).padding(.bottom, 12)
        if isOverVideo {
            row
                // La luz de la pestaña entra también al panel.
                .background {
                    RoundedRectangle(cornerRadius: 26, style: .continuous).fill(.litFill).opacity(isLit ? 0.34 : 0)
                        .animation(.smooth(duration: 0.6), value: isLit)
                }
                .glassEffect(.regular.tint(.black.opacity(0.5)), in: .rect(cornerRadius: 26))
        } else {
            row.background {
                RoundedRectangle(cornerRadius: 26, style: .continuous).fill(LinearGradient(colors: [
                    Color(red: 0.21, green: 0.075, blue: 0.094), Color(red: 0.145, green: 0.063, blue: 0.075), Color(red: 0.082, green: 0.063, blue: 0.067),
                ], startPoint: .leading, endPoint: .trailing))
            }
            .hairline(26)
        }
    }
}

/// Ícono redondo con su nombre debajo.
struct ActionLabel: View {
    enum Kind { case quiet, main, off }
    let title: String
    let symbol: String
    var kind = Kind.quiet
    @Environment(\.verticalSizeClass) private var height
    @Environment(\.usesCompactActions) private var isCompact

    private var showsTitle: Bool { height != .compact && !isCompact }

    var body: some View {
        VStack(spacing: 7) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(kind == .off ? .black : .white)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: size, height: size)
                .background {
                    switch kind {
                    case .quiet: Circle().fill(.quietFill)
                    case .main: Circle().fill(.accentFill)
                    case .off: Circle().fill(.white)
                    }
                }
            // En horizontal solo van los íconos, para no tapar la imagen.
            if showsTitle {
                Text(title).font(.caption).lineLimit(1).minimumScaleFactor(0.8)
                    .foregroundStyle(kind == .quiet ? Color.white.opacity(0.66) : .white)
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
    }

    private var size: CGFloat { showsTitle ? 52 : 46 }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
            // Soltar justo en el borde también cuenta: la zona no se encoge con la animación.
            .padding(5).contentShape(.rect).padding(-5)
    }
}

/// Botón ancho con la acción principal de una pantalla.
struct MainButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline).foregroundStyle(.white)
            .padding(.horizontal, 30).frame(minHeight: 56)
            .background(.accentFill, in: .capsule)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
            // Soltar justo en el borde también cuenta: la zona no se encoge con la animación.
            .padding(5).contentShape(.rect).padding(-5)
    }
}

/// Cuadro redondeado con ícono, para avisos y filas.
struct IconTile: View {
    let symbol: String
    var color = Color.white.opacity(0.85)

    var body: some View {
        Image(systemName: symbol).font(.system(size: 17, weight: .medium)).foregroundStyle(color)
            .frame(width: 42, height: 42)
            .background(.white.opacity(0.1), in: .rect(cornerRadius: 12))
    }
}
