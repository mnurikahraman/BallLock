import SwiftUI

/// Tutorial cards plus sound / start / records buttons under the menu dial.
struct MenuControls: View {
    let model: GameModel

    var body: some View {
        VStack(spacing: Spacing.m) {
            ViewThatFits(in: .vertical) {
                tutorial
                Color.clear.frame(height: 0)
            }

            DailyButton(model: model)

            HStack(spacing: Spacing.m) {
                RoundIconButton(
                    systemImage: model.progress.soundOn ? "speaker.wave.2.fill" : "speaker.slash.fill",
                    label: model.progress.soundOn ? Text("Sesi kapat") : Text("Sesi aç")
                ) {
                    model.toggleSound()
                }

                Button {
                    model.play()
                } label: {
                    HStack(spacing: Spacing.m) {
                        Image(systemName: "play.fill")
                            .font(.title2)
                        VStack(spacing: 0) {
                            Text("BAŞLA")
                                .font(.display(.largeTitle))
                            if model.progress.level > 1 {
                                Text("LEVEL \(model.progress.level)")
                                    .font(.display(.footnote, weight: .semibold))
                                    .opacity(0.75)
                            }
                        }
                    }
                }
                .buttonStyle(StartButtonStyle())
                .modifier(PulsingGlow())

                RoundIconButton(systemImage: "trophy.fill", label: Text("Rekorlar")) {
                    model.openSheet(.records)
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private var tutorial: some View {
        // Cards share the tallest card's height; chevrons sit centred between them.
        HStack(alignment: .center, spacing: Spacing.xs) {
            TutorialCard(icon: .tapStep, text: Text("1. İbre topa gelirken ") + Text("dokun!").foregroundStyle(Palette.gold))
            Chevron()
            TutorialCard(icon: .popStep, text: Text("2. Top patlar, ibre ") + Text("yön değiştirir!").foregroundStyle(Palette.gold))
            Chevron()
            TutorialCard(icon: .nextStep, text: Text("3. Diğer ") + Text("topu patlat!").foregroundStyle(Palette.gold))
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}

/// Today's shared lock, with today's result and the running streak.
private struct DailyButton: View {
    let model: GameModel

    var body: some View {
        let today = model.today()
        let result = model.progress.dailyResult(on: today)
        let streak = model.progress.dailyStreak(on: today)
        Button {
            model.playDaily()
        } label: {
            HStack(spacing: Spacing.m) {
                Image(systemName: "calendar.badge.clock")
                    .font(.title2)
                    .foregroundStyle(Palette.cyan)
                VStack(alignment: .leading, spacing: 0) {
                    Text("GÜNLÜK KİLİT")
                        .font(.display(.headline))
                        .foregroundStyle(Palette.ink)
                    if let result {
                        Group {
                            if result.stars > 0 {
                                Text("Bugün açıldı · \(result.score.formatted()) puan")
                            } else {
                                Text("Bugün denendi · tekrar dene")
                            }
                        }
                        .font(.display(.caption, weight: .medium))
                        .foregroundStyle(Palette.mute)
                    } else {
                        Text("Yeni kilit hazır!")
                            .font(.display(.caption, weight: .semibold))
                            .foregroundStyle(Palette.gold)
                    }
                }
                Spacer(minLength: Spacing.s)
                if let result, result.stars > 0 {
                    HStack(spacing: 1) {
                        ForEach(0..<3, id: \.self) { index in
                            Image(systemName: "star.fill")
                                .font(.caption)
                                .foregroundStyle(index < result.stars ? Palette.gold : Palette.heartOff)
                        }
                    }
                }
                if streak > 0 {
                    Label {
                        Text("\(streak)")
                    } icon: {
                        Image(systemName: "flame.fill")
                    }
                    .font(.display(.headline))
                    .foregroundStyle(Color(hex: 0xFF8A1A))
                    .accessibilityLabel(Text("Seri: \(streak) gün"))
                }
            }
            .padding(.horizontal, Spacing.l)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Capsule().fill(Color(hex: 0x060A18, opacity: 0.88)))
            .overlay(Capsule().stroke(Palette.cyan.opacity(0.7), lineWidth: 2))
            .shadow(color: Palette.cyan.opacity(0.35), radius: 8)
        }
        .buttonStyle(PressScaleButtonStyle())
    }
}

private struct TutorialCard: View {
    let icon: DialIcon.Style
    let text: Text

    var body: some View {
        VStack(spacing: Spacing.xs) {
            DialIcon(style: icon)
                .frame(height: 54)
            text
                .font(.display(.footnote, weight: .medium))
                .foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.horizontal, Spacing.xs)
        .padding(.vertical, Spacing.s)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: 0x060A18, opacity: 0.88)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: 0x34446E), lineWidth: 2))
    }
}

private struct Chevron: View {
    var body: some View {
        Text(verbatim: "›")
            .font(.display(.title2))
            .foregroundStyle(Palette.gold)
            .accessibilityHidden(true)
    }
}

struct RoundIconButton: View {
    let systemImage: String
    let label: Text
    let action: @MainActor () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(
                    Circle().fill(RadialGradient(colors: [Color(hex: 0x2B3D70), Color(hex: 0x0A1230)], center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: 30))
                )
                .overlay(Circle().stroke(Color(hex: 0x6582C4), lineWidth: 2))
                .shadow(color: Color(hex: 0x3C82FF).opacity(0.55), radius: 7)
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel(label)
    }
}

struct PressScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.92 : 1)
    }
}

/// The big gold BAŞLA button.
struct StartButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Palette.goldInk)
            .frame(maxWidth: 310, minHeight: 66)
            .frame(maxWidth: .infinity)
            .background(Capsule().fill(Palette.goldButton))
            .overlay(Capsule().stroke(Color(hex: 0xFFEAA6), lineWidth: 3))
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
    }
}

/// Slow breathing glow behind the start button (off with Reduce Motion).
struct PulsingGlow: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bright = false

    func body(content: Content) -> some View {
        content
            .shadow(color: Color(hex: 0xFFAA00).opacity(bright ? 0.85 : 0.55), radius: bright ? 20 : 13)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { bright = true }
            }
    }
}
