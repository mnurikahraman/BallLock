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
            metal: [0xE4EBF6, 0x6C778C, 0xC6CFDD, 0x4A5366, 0xB3BDCD],
            needle: 0x38E1FF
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

/// Full-screen background for a theme: radial ground plus neon light leaking in from the corners.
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
            LinearGradient(colors: [left.opacity(0.4), .clear], startPoint: .topLeading, endPoint: UnitPoint(x: 0.35, y: 0.25))
            LinearGradient(colors: [right.opacity(0.45), .clear], startPoint: .topTrailing, endPoint: UnitPoint(x: 0.65, y: 0.25))
            LinearGradient(colors: [left.opacity(0.3), .clear], startPoint: .bottomLeading, endPoint: UnitPoint(x: 0.3, y: 0.8))
            LinearGradient(colors: [right.opacity(0.35), .clear], startPoint: .bottomTrailing, endPoint: UnitPoint(x: 0.7, y: 0.8))
        }
        .ignoresSafeArea()
    }
}
