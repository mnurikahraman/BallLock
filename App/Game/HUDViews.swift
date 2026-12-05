import BallLockCore
import SwiftUI

struct HUDView: View {
    let model: GameModel

    var body: some View {
        let hud = model.hud
        VStack(spacing: Spacing.s) {
            HStack(spacing: Spacing.s) {
                StatPanel(title: "TOP", value: "\(hud.ballsLeft)", glow: Color(hex: model.theme.neonLeft))
                LevelBadge(title: hud.isDaily ? "GÜNLÜK" : "LEVEL", level: hud.level)
                StatPanel(
                    title: hud.isDaily ? "BUGÜN EN İYİ" : "REKOR",
                    value: hud.highScore.formatted(),
                    glow: Color(hex: model.theme.neonRight),
                    valueColor: Palette.gold
                )
            }
            HStack {
                if model.screen == .game {
                    LivesView(lives: hud.lives)
                    Spacer()
                    RoundIconButton(systemImage: "pause.fill", label: Text("Duraklat")) {
                        model.buttonClick()
                        model.pause()
                    }
                } else {
                    Spacer()
                    RoundIconButton(systemImage: "gearshape.fill", label: Text("Ayarlar")) {
                        model.openSheet(.settings)
                    }
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

struct StatPanel: View {
    let title: LocalizedStringKey
    let value: String
    var glow: Color = Palette.blue
    var valueColor: Color = Palette.ink
    var highlighted = false

    var body: some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.display(.caption, weight: .semibold))
                .foregroundStyle(Palette.label)
            Text(verbatim: value)
                .font(.display(.title2))
                .foregroundStyle(highlighted ? Palette.gold : valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, minHeight: 58)
        .background(
            RoundedRectangle(cornerRadius: Radius.panel)
                .fill(
                    highlighted
                        ? LinearGradient(colors: [Color(hex: 0x3A1408), Color(hex: 0x160A06)], startPoint: .top, endPoint: .bottom)
                        : LinearGradient(colors: [Palette.panel, Palette.panelDeep], startPoint: .top, endPoint: .bottom)
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: Radius.panel)
                .stroke(highlighted ? Palette.gold : Palette.panelEdge, lineWidth: 2)
        )
        .shadow(color: (highlighted ? Color.orange : glow).opacity(highlighted ? 0.7 : 0.35), radius: highlighted ? 11 : 8)
        .accessibilityElement(children: .combine)
    }
}

struct LevelBadge: View {
    var title: LocalizedStringKey = "LEVEL"
    let level: Int

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.display(.caption, weight: .semibold))
                .foregroundStyle(Palette.label)
            Text(verbatim: "\(level)")
                .font(.display(.largeTitle))
                .foregroundStyle(
                    LinearGradient(colors: [Color(hex: 0xFFF6B0), Palette.gold, Color(hex: 0xFF9F00)], startPoint: .top, endPoint: .bottom)
                )
                .shadow(color: Color(hex: 0xFFBE00).opacity(0.55), radius: 6)
                .contentTransition(.numericText())
        }
        .frame(minWidth: 88, minHeight: 72)
        .padding(.horizontal, Spacing.s)
        .background(RoundedRectangle(cornerRadius: Radius.panel).fill(Palette.panelDeep))
        .overlay(RoundedRectangle(cornerRadius: Radius.panel).stroke(Palette.panelEdge, lineWidth: 2))
        .accessibilityElement(children: .combine)
    }
}

struct LivesView: View {
    let lives: Int

    var body: some View {
        HStack(spacing: Spacing.xs) {
            ForEach(0..<GameSession.startingLives, id: \.self) { index in
                let alive = index < lives
                Image(systemName: "heart.fill")
                    .font(.title2)
                    .foregroundStyle(alive ? Palette.red : Palette.heartOff)
                    .shadow(color: alive ? Palette.red.opacity(0.8) : .clear, radius: 5)
                    .scaleEffect(alive ? 1 : 0.85)
            }
        }
        .animation(.easeOut(duration: 0.2), value: lives)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Kalan can: \(lives)"))
    }
}

struct ScoreBar: View {
    let score: Int
    let combo: Int

    var body: some View {
        HStack(spacing: Spacing.s) {
            StatPanel(title: "SKOR", value: score.formatted())
            StatPanel(title: "KOMBO", value: "x\(combo)", highlighted: combo >= 3)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}
