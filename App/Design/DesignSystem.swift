import SwiftUI

extension Color {
    /// sRGB colour from a 0xRRGGBB literal.
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

/// Neon arcade palette from the prototype: navy ground, red left / blue right, cyan needle, gold accents.
enum Palette {
    static let backgroundTop = Color(hex: 0x0C1838)
    static let backgroundMid = Color(hex: 0x060B1C)
    static let background = Color(hex: 0x03050C)

    static let red = Color(hex: 0xFF3B3B)
    static let blue = Color(hex: 0x2F8CFF)
    static let cyan = Color(hex: 0x38E1FF)
    static let gold = Color(hex: 0xFFD23F)
    static let ink = Color(hex: 0xEEF3FF)
    static let mute = Color(hex: 0x9FB4DD)
    static let label = Color(hex: 0xA9C8FF)

    static let neonRed = Color(hex: 0xFF3A24)
    static let neonBlue = Color(hex: 0x1F8DFF)
    static let needleFlash = Color(hex: 0xBFF6FF)
    static let miss = Color(hex: 0xFF4A4A)

    static let panel = Color(hex: 0x0F1A3D)
    static let panelDeep = Color(hex: 0x070C1F)
    static let panelEdge = Color(hex: 0x6A7FB0)
    static let heartOff = Color(hex: 0x252C48)
    static let goldInk = Color(hex: 0x2A1600)

    static let goldButton = LinearGradient(
        colors: [Color(hex: 0xFFE56E), Color(hex: 0xFFB400), Color(hex: 0xF08A00)],
        startPoint: .top,
        endPoint: .bottom
    )
}

/// Rectangle with cut (bevelled) corners, used for HUD panels and how-to cards.
struct ChamferedRectangle: InsettableShape {
    var cut: CGFloat = 12
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        let c = min(max(0, cut - inset * 0.4), r.width / 2, r.height / 2)
        var p = Path()
        p.move(to: CGPoint(x: r.minX + c, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - c, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY + c))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - c))
        p.addLine(to: CGPoint(x: r.maxX - c, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + c, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY - c))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + c))
        p.closeSubpath()
        return p
    }

    func inset(by amount: CGFloat) -> ChamferedRectangle {
        ChamferedRectangle(cut: cut, inset: inset + amount)
    }
}

extension Palette {
    /// Bright steel-blue edge of HUD panels.
    static let panelBorder = LinearGradient(
        colors: [Color(hex: 0xB8D8FF), Color(hex: 0x3D74E8), Color(hex: 0x16306E), Color(hex: 0x7FB0FF)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let panelFill = RadialGradient(
        colors: [Color(hex: 0x17275A), Color(hex: 0x070C20)],
        center: .top,
        startRadius: 0,
        endRadius: 110
    )
}

/// HUD panel look: dark fill, bevelled corners, steel-blue edge and a blue glow.
struct HUDPanelBackground: ViewModifier {
    var cut: CGFloat = 12
    var glow: Color = Palette.blue

    func body(content: Content) -> some View {
        content
            .background(ChamferedRectangle(cut: cut).fill(Palette.panelFill))
            .overlay(ChamferedRectangle(cut: cut).strokeBorder(Palette.panelBorder, lineWidth: 2))
            .shadow(color: glow.opacity(0.6), radius: 7)
    }
}

extension View {
    func hudPanel(cut: CGFloat = 12, glow: Color = Palette.blue) -> some View {
        modifier(HUDPanelBackground(cut: cut, glow: glow))
    }
}

enum Spacing {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
}

enum Radius {
    static let panel: CGFloat = 12
    static let overlay: CGFloat = 18
}

enum Motion {
    static let overlay = Animation.easeOut(duration: 0.25)
}

extension Font {
    /// Oswald, the prototype's condensed display face (bundled, SIL OFL; see Resources/Fonts/OFL.txt).
    /// Scales with Dynamic Type relative to `style`.
    static func display(_ style: Font.TextStyle, weight: Font.Weight = .bold) -> Font {
        .custom(oswald(weight), size: baseSize(style), relativeTo: style)
    }

    static func display(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .custom(oswald(weight), fixedSize: size)
    }

    /// PostScript names of the bundled weights; lighter requests use Medium.
    static func oswald(_ weight: Font.Weight) -> String {
        switch weight {
        case .bold, .heavy, .black: "Oswald-Bold"
        case .semibold: "Oswald-SemiBold"
        default: "Oswald-Medium"
        }
    }

    /// Default (Large) sizes of the system text styles.
    private static func baseSize(_ style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: 34
        case .title: 28
        case .title2: 22
        case .title3: 20
        case .headline, .body: 17
        case .callout: 16
        case .subheadline: 15
        case .footnote: 13
        case .caption: 12
        case .caption2: 11
        @unknown default: 17
        }
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.display(.title3))
            .foregroundStyle(Palette.goldInk)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Capsule().fill(Palette.goldButton))
            .overlay(Capsule().stroke(Color(hex: 0xFFEAA6), lineWidth: 2))
            .shadow(color: Palette.gold.opacity(0.5), radius: 10)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

struct DangerButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.display(.headline))
            .foregroundStyle(Color(hex: 0xFF8A8A))
            .frame(maxWidth: .infinity, minHeight: 48)
            .overlay(Capsule().stroke(Color(hex: 0xFF5A5A), lineWidth: 2))
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.display(.headline))
            .foregroundStyle(Palette.ink)
            .frame(maxWidth: .infinity, minHeight: 48)
            .overlay(Capsule().stroke(Color(hex: 0x4D6299), lineWidth: 2))
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}
