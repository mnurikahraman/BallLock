import SwiftUI

/// Pause, level-cleared and game-over cards.
struct GameOverlayView: View {
    let overlay: GameOverlay
    let onContinue: @MainActor () -> Void
    let onRestart: @MainActor () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.62)
                .ignoresSafeArea()

            VStack(spacing: Spacing.m) {
                content
            }
            .padding(Spacing.xl)
            .frame(maxWidth: 360)
            .background(
                RoundedRectangle(cornerRadius: Radius.overlay)
                    .fill(LinearGradient(colors: [Color(hex: 0x101C40), Color(hex: 0x070C20)], startPoint: .top, endPoint: .bottom))
            )
            .overlay(
                RoundedRectangle(cornerRadius: Radius.overlay)
                    .stroke(
                        LinearGradient(colors: [Palette.red, Color(hex: 0x7A5CFF), Palette.blue], startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 2
                    )
            )
            .shadow(color: Color(hex: 0x5078FF).opacity(0.4), radius: 22)
            .padding(Spacing.xl)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch overlay {
        case .paused:
            Text("DURAKLATILDI")
                .font(.display(.largeTitle))
                .foregroundStyle(Palette.ink)
            Button("DEVAM ET") { onContinue() }
                .buttonStyle(PrimaryButtonStyle())
            Button("BÖLÜMÜ YENİDEN BAŞLAT") { onRestart() }
                .buttonStyle(SecondaryButtonStyle())

        case let .cleared(summary):
            Text("BÖLÜM TAMAMLANDI!")
                .font(.display(.title))
                .foregroundStyle(Palette.gold)
                .multilineTextAlignment(.center)
            Text("Level \(summary.clearedLevel + 1) kilidi açıldı")
                .font(.display(.headline, weight: .medium))
                .foregroundStyle(Palette.mute)
            StarsView(stars: summary.stars)
            StatGrid(items: [
                ("Skor", summary.score.formatted()),
                ("Bölüm bonusu", "+" + summary.bonus.formatted()),
                ("Mükemmel", "\(summary.perfects)/\(summary.balls)"),
                ("En iyi kombo", "x\(summary.bestCombo)"),
            ])
            Button("SONRAKİ BÖLÜM") { onContinue() }
                .buttonStyle(PrimaryButtonStyle())

        case let .over(summary):
            Text("OYUN BİTTİ")
                .font(.display(.largeTitle))
                .foregroundStyle(Palette.miss)
            Text("Canların tükendi")
                .font(.display(.headline, weight: .medium))
                .foregroundStyle(Palette.mute)
            if summary.isNewRecord {
                Text("YENİ REKOR!")
                    .font(.display(.headline))
                    .foregroundStyle(Palette.goldInk)
                    .padding(.horizontal, Spacing.l)
                    .padding(.vertical, Spacing.xs)
                    .background(Capsule().fill(Palette.goldButton))
            }
            StatGrid(items: [
                ("Skor", summary.score.formatted()),
                ("Rekor", summary.highScore.formatted()),
                ("Ulaşılan level", "\(summary.level)"),
                ("En iyi kombo", "x\(summary.bestCombo)"),
            ])
            Button("TEKRAR DENE") { onContinue() }
                .buttonStyle(PrimaryButtonStyle())
        }
    }
}

private struct StarsView: View {
    let stars: Int

    var body: some View {
        HStack(spacing: Spacing.s) {
            ForEach(0..<3, id: \.self) { index in
                Image(systemName: "star.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(index < stars ? Palette.gold : Palette.heartOff)
                    .shadow(color: index < stars ? Palette.gold.opacity(0.8) : .clear, radius: 6)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(stars) yıldız"))
    }
}

private struct StatGrid: View {
    let items: [(LocalizedStringKey, String)]

    var body: some View {
        Grid(horizontalSpacing: Spacing.s, verticalSpacing: Spacing.s) {
            ForEach(0..<(items.count + 1) / 2, id: \.self) { row in
                GridRow {
                    ForEach(row * 2..<min(row * 2 + 2, items.count), id: \.self) { index in
                        VStack(spacing: 2) {
                            Text(items[index].0)
                                .font(.display(.subheadline, weight: .medium))
                                .foregroundStyle(Palette.mute)
                            Text(verbatim: items[index].1)
                                .font(.display(.title2))
                                .foregroundStyle(Palette.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Spacing.s)
                        .background(RoundedRectangle(cornerRadius: 10).fill(.white.opacity(0.04)))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: 0x24345E), lineWidth: 1))
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
}
