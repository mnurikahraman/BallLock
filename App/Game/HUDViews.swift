import BallLockCore
import SwiftUI

struct HUDView: View {
    let model: GameModel

    var body: some View {
        let hud = model.hud
        VStack(spacing: Spacing.s) {
            HStack(spacing: Spacing.m) {
                StatPanel(title: "TOP", value: "\(hud.ballsLeft)", icon: .orb)
                LevelBadge(title: hud.isDaily ? "GÜNLÜK" : "LEVEL", level: hud.level)
                StatPanel(
                    title: hud.isDaily ? "BUGÜN EN İYİ" : "REKOR",
                    value: hud.highScore.formatted(),
                    valueColor: Palette.gold,
                    icon: .crown
                )
            }
            .background {
                // Connector bar behind the three panels.
                Capsule()
                    .fill(LinearGradient(colors: [Color(hex: 0x4F8DFF), Color(hex: 0x9CC8FF), Color(hex: 0x4F8DFF)], startPoint: .leading, endPoint: .trailing))
                    .frame(height: 5)
                    .padding(.horizontal, 40)
                    .shadow(color: Palette.blue, radius: 5)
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
    enum Icon { case orb, crown }

    let title: LocalizedStringKey
    let value: String
    var valueColor: Color = Palette.ink
    var highlighted = false
    var icon: Icon?

    var body: some View {
        HStack(spacing: Spacing.s) {
            switch icon {
            case .orb:
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [.white, Color(hex: 0xD99BFF), Color(hex: 0x9B2CFF), Color(hex: 0x3C0878)],
                            center: UnitPoint(x: 0.35, y: 0.3),
                            startRadius: 0,
                            endRadius: 18
                        )
                    )
                    .frame(width: 30, height: 30)
                    .shadow(color: Color(hex: 0xB04CFF), radius: 6)
                    .accessibilityHidden(true)
            case .crown:
                Image(systemName: "crown.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(LinearGradient(colors: [Color(hex: 0xFFF3A0), Color(hex: 0xFFC81E), Color(hex: 0xE08000)], startPoint: .top, endPoint: .bottom))
                    .shadow(color: Color(hex: 0xFFB400).opacity(0.7), radius: 4)
                    .accessibilityHidden(true)
            case nil:
                EmptyView()
            }
            VStack(alignment: icon == nil ? .center : .leading, spacing: 0) {
                Text(title)
                    .font(.display(.subheadline, weight: .semibold))
                    .foregroundStyle(Palette.label)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(verbatim: value)
                    .font(.display(.title2))
                    .foregroundStyle(highlighted ? Palette.gold : valueColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .contentTransition(.numericText())
            }
        }
        .padding(.horizontal, Spacing.s)
        .frame(maxWidth: .infinity, minHeight: 60)
        .hudPanel(glow: highlighted ? .orange : Palette.blue)
        .accessibilityElement(children: .combine)
    }
}

struct LevelBadge: View {
    var title: LocalizedStringKey = "LEVEL"
    let level: Int

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.display(.title3))
                .foregroundStyle(.white)
            Text(verbatim: "\(level)")
                .font(.display(.largeTitle))
                .foregroundStyle(
                    LinearGradient(colors: [Color(hex: 0xFFF6B0), Palette.gold, Color(hex: 0xFF9F00)], startPoint: .top, endPoint: .bottom)
                )
                .shadow(color: Color(hex: 0xFFBE00).opacity(0.55), radius: 6)
                .contentTransition(.numericText())
        }
        .frame(minWidth: 96, minHeight: 86)
        .padding(.horizontal, Spacing.s)
        .hudPanel(cut: 14)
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
