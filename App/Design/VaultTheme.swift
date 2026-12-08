import SwiftUI

/// The look of one 10-level chapter: background, dial face, neon halo and metal.
/// Chapter n uses `VaultTheme.all[n % count]`.
struct VaultTheme: Equatable, Sendable {
    let index: Int
    /// Shown when a chapter starts ("YENİ KASA: ZÜMRÜT").
    let name: String
    let backgroundTop: UInt32
    let backgroundMid: UInt32
    let background: UInt32
    /// Neon colours of the left and right halves of the halo (and the corner glows).
    let neonLeft: UInt32
    let neonRight: UInt32
    /// Dial face gradient: centre, middle, rim.
    let face: (UInt32, UInt32, UInt32)
    /// Metal ring gradient, top to bottom.
    let metal: [UInt32]
    let needle: UInt32

    static func == (a: VaultTheme, b: VaultTheme) -> Bool { a.index == b.index }

    static func forChapter(_ chapter: Int) -> VaultTheme {
        all[((chapter % all.count) + all.count) % all.count]
    }

    static let all: [VaultTheme] = [
        VaultTheme(
            index: 0, name: String(localized: "GECE MAVİSİ"),
            backgroundTop: 0x0C1838, backgroundMid: 0x060B1C, background: 0x03050C,
            neonLeft: 0xFF3A24, neonRight: 0x1F8DFF,
            face: (0x0E1C44, 0x060C22, 0x02040C),
            metal: [0xF4F7FC, 0x6C778C, 0xD8DEE8, 0x3E4656, 0xBAC3D2],
            needle: 0x3B8CFF
        ),
        VaultTheme(
            index: 1, name: String(localized: "ZÜMRÜT"),
            backgroundTop: 0x0A2A24, backgroundMid: 0x05140F, background: 0x020806,
            neonLeft: 0x19F08A, neonRight: 0x12C9D8,
            face: (0x0D3A30, 0x06201A, 0x020A08),
            metal: [0xE6F4EE, 0x5F7D72, 0xC2DDD2, 0x3E5A50, 0xA9C9BC],
            needle: 0x7CFFC4
        ),
        VaultTheme(
            index: 2, name: String(localized: "AMETİST"),
            backgroundTop: 0x22103E, backgroundMid: 0x10081F, background: 0x06030C,
            neonLeft: 0xFF4FD8, neonRight: 0x9B5CFF,
            face: (0x2A1650, 0x140A2C, 0x07030F),
            metal: [0xF0E8FA, 0x76668E, 0xD4C8E6, 0x4E4266, 0xBEB0D4],
            needle: 0xE59BFF
        ),
        VaultTheme(
            index: 3, name: String(localized: "KOR"),
            backgroundTop: 0x2E1006, backgroundMid: 0x160804, background: 0x080302,
            neonLeft: 0xFF2E4A, neonRight: 0xFF8A1A,
            face: (0x3A1A0C, 0x1E0C06, 0x0A0402),
            metal: [0xF6EBE4, 0x8A6E60, 0xDCC6BA, 0x5E463A, 0xC8AE9F],
            needle: 0xFFB85C
        ),
        VaultTheme(
            index: 4, name: String(localized: "ALTIN KASA"),
            backgroundTop: 0x2A2008, backgroundMid: 0x141004, background: 0x070502,
            neonLeft: 0xFFC83A, neonRight: 0xFFF1B0,
            face: (0x3A2E0E, 0x1E1606, 0x0A0702),
            metal: [0xFFF3C4, 0xA8862E, 0xF2D77A, 0x7A5E18, 0xE6C35C],
            needle: 0xFFF1B0
        ),
    ]
}

/// Full-screen background for a theme: dark ground, neon light pooling at the sides,
/// diagonal light beams from the corners and a scatter of embers.
struct VaultBackground: View {
    let theme: VaultTheme

    var body: some View {
        let left = Color(hex: theme.neonLeft)
        let right = Color(hex: theme.neonRight)
        ZStack {
            RadialGradient(
                colors: [Color(hex: theme.backgroundTop), Color(hex: theme.backgroundMid), Color(hex: theme.background)],
                center: UnitPoint(x: 0.5, y: 0.45),
                startRadius: 0,
                endRadius: 560
            )
            Canvas { context, size in
                let m = max(size.width, size.height)
                func pool(_ x: CGFloat, _ y: CGFloat, _ color: Color, _ radius: CGFloat, _ opacity: Double) {
                    context.fill(
                        Path(CGRect(origin: .zero, size: size)),
                        with: .radialGradient(Gradient(colors: [color.opacity(opacity), color.opacity(0)]), center: CGPoint(x: x, y: y), startRadius: 0, endRadius: radius)
                    )
                }
                pool(0, size.height * 0.18, left, m * 0.45, 0.4)
                pool(0, size.height * 0.86, left, m * 0.4, 0.27)
                pool(size.width, size.height * 0.18, right, m * 0.45, 0.4)
                pool(size.width, size.height * 0.86, right, m * 0.4, 0.27)

                var beams = context
                beams.blendMode = .plusLighter
                let d = CGFloat(0.5.squareRoot())
                let corners: [(CGPoint, CGFloat, CGFloat, Color)] = [
                    (.zero, d, d, left), (CGPoint(x: 0, y: size.height), d, -d, left),
                    (CGPoint(x: size.width, y: 0), -d, d, right), (CGPoint(x: size.width, y: size.height), -d, -d, right),
                ]
                for (origin, dx, dy, color) in corners {
                    for i in 0..<6 {
                        let offset = (CGFloat(i) - 1.5) * m * 0.045 + CGFloat(i % 2) * m * 0.012
                        let length = m * (0.28 + 0.1 * CGFloat((i * 7) % 3))
                        let start = CGPoint(x: origin.x - dy * offset, y: origin.y + dx * offset)
                        let end = CGPoint(x: start.x + dx * length, y: start.y + dy * length)
                        var beam = Path()
                        beam.move(to: start)
                        beam.addLine(to: end)
                        beams.stroke(
                            beam,
                            with: .linearGradient(Gradient(colors: [color.opacity(0.75), color.opacity(0)]), startPoint: start, endPoint: end),
                            lineWidth: i % 3 == 0 ? 3.5 : 1.6
                        )
                    }
                }
                // Embers: fixed pseudo-random dots.
                for i in 0..<30 {
                    let x = CGFloat((i * 7919) % 1000) / 1000 * size.width
                    let y = CGFloat((i * 104_729) % 1000) / 1000 * size.height
                    let r = 0.8 + CGFloat(i % 4) * 0.5
                    beams.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(Color(hex: 0xFFA040, opacity: 0.55)))
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
