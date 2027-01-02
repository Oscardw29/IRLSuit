import CoreText
import SwiftUI

/// El contorno de un texto como figura, para recortar vidrio con forma de letras.
struct GlyphShape: Shape {
    let text: String

    func path(in rect: CGRect) -> Path {
        let base = UIFont.systemFont(ofSize: 200, weight: .heavy)
        let font = CTFontCreateWithFontDescriptor(base.fontDescriptor as CTFontDescriptor, 200, nil)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font, .kern: -8]))
        let letters = CGMutablePath()
        for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
            let attributes = CTRunGetAttributes(run) as NSDictionary
            // Un símbolo o emoji del nombre usa otra letra que la pedida.
            guard let value = attributes[kCTFontAttributeName] else { continue }
            let runFont = value as! CTFont
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count), spots = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(), &glyphs)
            CTRunGetPositions(run, CFRange(), &spots)
            for (glyph, spot) in zip(glyphs, spots) {
                if let path = CTFontCreatePathForGlyph(runFont, glyph, nil) {
                    letters.addPath(path, transform: CGAffineTransform(translationX: spot.x, y: spot.y))
                }
            }
        }
        // Donde una letra toca a la otra, los contornos se funden: si no, el filo se dibuja por dentro.
        let word = letters.normalized(using: .winding)
        let bounds = word.boundingBoxOfPath
        guard !bounds.isNull, bounds.width > 0, bounds.height > 0 else { return Path() }
        let scale = min(rect.width / bounds.width, rect.height / (base.capHeight * 1.02))
        // Centrado y un poco hundido bajo el borde, con el eje vertical de Core Text invertido.
        let sunk = base.capHeight * scale * 0.14
        let move = CGAffineTransform(translationX: rect.midX - bounds.midX * scale, y: rect.maxY + sunk).scaledBy(x: scale, y: -scale)
        return Path(word).applying(move)
    }
}

/// Letras enormes de vidrio, apoyadas en el borde de abajo y un poco hundidas.
struct GlassText: View {
    let text: String

    var body: some View {
        let shape = GlyphShape(text: text)
        // Sin el vidrio del sistema: dobla el paisaje dentro de cada letra y parecen bordes internos.
        ZStack {
            shape.fill(LinearGradient(colors: [.white.opacity(0.66), .white.opacity(0.24)], startPoint: .top, endPoint: .bottom))
            shape.stroke(LinearGradient(colors: [.white.opacity(0.7), .white.opacity(0.12)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.7)
        }
        .shadow(color: .black.opacity(0.18), radius: 8, y: 2)
        .accessibilityHidden(true)
    }
}

/// Tarjeta con imagen de fondo, letras de vidrio y datos arriba.
struct PictureCard<Picture: View, Corner: View>: View {
    let title: String
    let note: String
    let height: CGFloat
    @ViewBuilder let picture: Picture
    @ViewBuilder let corner: Corner

    var body: some View {
        picture
            .frame(maxWidth: .infinity).frame(height: height)
            .overlay { LinearGradient(colors: [.black.opacity(0.22), .clear, .black.opacity(0.25)], startPoint: .top, endPoint: .bottom) }
            .overlay(alignment: .bottom) {
                GlassText(text: title)
                    .frame(height: height * 0.5).padding(.horizontal, 20)
            }
            .overlay(alignment: .topLeading) {
                Text(note).font(.footnote.weight(.semibold)).foregroundStyle(.white).lineLimit(1)
                    .padding(.horizontal, 15).frame(minHeight: 34)
                    .glassEffect(.clear.tint(.black.opacity(0.18)), in: .capsule)
                    .padding(14)
            }
            .overlay(alignment: .topTrailing) { corner.padding(14) }
            .clipShape(.rect(cornerRadius: 30))
            .contentShape(.rect(cornerRadius: 30))
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}
