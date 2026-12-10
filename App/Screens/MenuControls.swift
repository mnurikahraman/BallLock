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

            HStack(spacing: Spacing.s) {
                DailyButton(model: model)
                MenuChip(systemImage: "square.grid.3x3.fill", label: Text("Bölümler")) {
                    model.openSheet(.levels)
                }
                MenuChip(systemImage: "list.number", label: Text("Lider tablosu")) {
                    model.openLeaderboard()
                }
            }

            HStack(spacing: Spacing.m) {
                RoundIconButton(
                    systemImage: model.progress.soundOn ? "speaker.wave.2.fill" : "speaker.slash.fill",
                    label: model.progress.soundOn ? Text("Sesi kapat") : Text("Sesi aç"),
                    size: 64
                ) {
                    model.toggleSound()
                }

                Button {
                    model.play()
                } label: {
                    HStack(spacing: Spacing.m) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 30))
                        VStack(alignment: .leading, spacing: 0) {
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

                RoundIconButton(systemImage: "trophy.fill", label: Text("Rekorlar"), size: 64) {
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

/// Small capsule button beside the daily lock (level list, leaderboard).
private struct MenuChip: View {
    let systemImage: String
    let label: Text
    let action: @MainActor () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Palette.cyan)
                .frame(width: 52, height: 52)
                .background(Circle().fill(Color(hex: 0x060A18, opacity: 0.88)))
                .overlay(Circle().stroke(Palette.cyan.opacity(0.7), lineWidth: 2))
                .shadow(color: Palette.cyan.opacity(0.35), radius: 8)
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel(label)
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
            .padding(.horizontal, Spacing.m)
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
        .background(ChamferedRectangle(cut: 9).fill(LinearGradient(colors: [Color(hex: 0x0B1430), Color(hex: 0x050A1A)], startPoint: .top, endPoint: .bottom)))
        .overlay(ChamferedRectangle(cut: 9).strokeBorder(Palette.panelBorder, lineWidth: 1.5))
        .shadow(color: Palette.blue.opacity(0.35), radius: 6)
    }
}

private struct Chevron: View {
    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        Text(verbatim: layoutDirection == .rightToLeft ? "‹" : "›")
            .font(.display(.title))
            .foregroundStyle(Color(hex: 0xFFC83A))
            .shadow(color: Color(hex: 0xFFB400), radius: 5)
            .accessibilityHidden(true)
    }
}

/// Glossy blue round button.
struct RoundIconButton: View {
    let systemImage: String
    let label: Text
    var size: CGFloat = 50
    let action: @MainActor () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: size * 0.4, weight: .bold))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.5), radius: 1, y: 1)
                .frame(width: size, height: size)
                .background(
                    Circle().fill(
                        RadialGradient(
                            colors: [Color(hex: 0x4E8BFF), Color(hex: 0x1A47C0), Color(hex: 0x081A52)],
                            center: UnitPoint(x: 0.5, y: 0.28),
                            startRadius: 0,
                            endRadius: size * 0.62
                        )
                    )
                )
                .overlay(
                    // Top gloss.
                    Ellipse()
                        .fill(LinearGradient(colors: [.white.opacity(0.4), .clear], startPoint: .top, endPoint: .bottom))
                        .frame(width: size * 0.7, height: size * 0.36)
                        .offset(y: -size * 0.24)
                        .allowsHitTesting(false)
                )
                .overlay(Circle().strokeBorder(Color(hex: 0xA8CBFF), lineWidth: 2.5))
                .shadow(color: Color(hex: 0x3D8BFF).opacity(0.7), radius: 8)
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
            .foregroundStyle(Color(hex: 0x3A1C00))
            .frame(maxWidth: 310, minHeight: 72)
            .frame(maxWidth: .infinity)
            .background(Capsule().fill(LinearGradient(colors: [Color(hex: 0xFFF27E), Color(hex: 0xFFC81E), Color(hex: 0xFF9800)], startPoint: .top, endPoint: .bottom)))
            .overlay(
                // Glossy top band and darker bottom lip.
                Capsule()
                    .fill(LinearGradient(colors: [.white.opacity(0.45), .clear], startPoint: .top, endPoint: .center))
                    .padding(.horizontal, 14)
                    .padding(.top, 4)
                    .padding(.bottom, 30)
                    .allowsHitTesting(false)
            )
            .overlay(Capsule().strokeBorder(Color(hex: 0xFFF0A8), lineWidth: 3))
            .background(Capsule().stroke(Color(hex: 0x7A3A00, opacity: 0.7), lineWidth: 8))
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
