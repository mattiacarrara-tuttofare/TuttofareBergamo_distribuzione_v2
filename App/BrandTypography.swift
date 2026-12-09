import SwiftUI
import CoreText

enum BrandFont {
    static func register() {
        guard let url = Bundle.main.url(forResource: "Manrope", withExtension: "ttf") else { return }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }
    static func sized(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("Manrope-Regular", size: size, relativeTo: style)
    }
    static let largeTitle = sized(34, relativeTo: .largeTitle)
    static let title = sized(28, relativeTo: .title)
    static let title2 = sized(23, relativeTo: .title2)
    static let title3 = sized(20, relativeTo: .title3)
    static let headline = sized(17, relativeTo: .headline).weight(.bold)
    static let body = sized(17)
    static let subheadline = sized(15, relativeTo: .subheadline)
    static let footnote = sized(13, relativeTo: .footnote)
    static let caption = sized(12, relativeTo: .caption)
    static let caption2 = sized(11, relativeTo: .caption2)
}

/// The cut corner used by the company website. Labels keep a full rectangular hit area.
struct BrandCutCorner: Shape {
    var cut: CGFloat = 18
    func path(in rect: CGRect) -> Path {
        let c = min(cut, min(rect.width, rect.height) / 3)
        return Path { p in
            p.move(to: .init(x: rect.minX, y: rect.minY))
            p.addLine(to: .init(x: rect.maxX, y: rect.minY))
            p.addLine(to: .init(x: rect.maxX, y: rect.maxY - c))
            p.addLine(to: .init(x: rect.maxX - c, y: rect.maxY))
            p.addLine(to: .init(x: rect.minX, y: rect.maxY))
            p.closeSubpath()
        }
    }
}
