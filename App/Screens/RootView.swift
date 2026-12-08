import BallLockCore
import SwiftUI

/// Splash → menu → game, sharing one background, HUD and dial.
struct RootView: View {
    @State private var model = GameModel()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let vibrate = model.progress.vibrationOn

        ZStack {
            VaultBackground(theme: model.theme)
                .id(model.theme.index)
                .transition(.opacity)

            if model.screen != .splash {
                VStack(spacing: Spacing.s) {
                    HUDView(model: model)
                    DialStage(model: model)
                    if model.screen == .menu {
                        MenuControls(model: model)
                    } else {
                        ScoreBar(score: model.hud.score, combo: model.hud.combo)
                    }
                }
                .padding(.horizontal, Spacing.m)
                .padding(.vertical, Spacing.s)
            }

            if let overlay = model.overlay, model.sheet == nil {
                GameOverlayView(overlay: overlay, model: model)
                    .transition(.opacity)
            }

            if let sheet = model.sheet {
                SheetView(sheet: sheet, model: model)
                    .transition(.opacity)
            }

            if model.screen == .splash {
                SplashView { model.finishSplash() }
                    .transition(.opacity)
            }
        }
        .animation(Motion.overlay, value: model.overlay)
        .animation(Motion.overlay, value: model.sheet)
        .animation(.easeOut(duration: 0.5), value: model.screen)
        .animation(.easeInOut(duration: 1.2), value: model.theme)
        .onAppear {
            model.setReduceMotion(reduceMotion)
            #if DEBUG
            if let scene = UserDefaults.standard.string(forKey: "scene") {
                model.applyDebugScene(scene)
            }
            #endif
        }
        .onChange(of: reduceMotion) { _, enabled in model.setReduceMotion(enabled) }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { model.pause() }
        }
        .sensoryFeedback(trigger: model.hitCount) { _, _ in vibrate ? .impact(weight: .light) : nil }
        .sensoryFeedback(trigger: model.missCount) { _, _ in vibrate ? .error : nil }
        .sensoryFeedback(trigger: model.clearCount) { _, _ in vibrate ? .success : nil }
    }

}

/// The dial. During a game the whole area is the button: a touch counts the moment the finger lands.
struct DialStage: View {
    let model: GameModel
    @State private var touchActive = false

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: model.overlay == .paused)) { timeline in
            let now = timeline.date.timeIntervalSinceReferenceDate
            let frame = model.frame(at: now)
            Canvas { context, size in
                DialRenderer.draw(frame, in: &context, size: size)
            }
            .onChange(of: now) { _, time in
                model.tick(to: time)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topTrailing) {
            // Beside the top ball, where the hand taps.
            if model.screen == .menu {
                HintBubble()
                    .padding(.top, Spacing.xs)
                    .padding(.trailing, Spacing.s)
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    guard !touchActive else { return }
                    touchActive = true
                    model.touchDown(at: value.time.timeIntervalSinceReferenceDate)
                }
                .onEnded { _ in touchActive = false }
        )
        .accessibilityElement()
        .accessibilityLabel(Text("Kilit kadranı"))
        .accessibilityHint(model.screen == .game ? Text("İbre topun üzerindeyken dokun") : Text(""))
        .accessibilityAddTraits(model.screen == .game ? .isButton : [])
        .accessibilityAction {
            model.touchDown(at: Date().timeIntervalSinceReferenceDate)
        }
    }
}

private struct HintBubble: View {
    var body: some View {
        VStack(spacing: 0) {
            Text("İbre topa geldiğinde")
                .font(.display(.subheadline, weight: .medium))
                .foregroundStyle(Palette.ink)
            Text("DOKUN!")
                .font(.display(.title2))
                .foregroundStyle(Palette.gold)
                .shadow(color: Palette.gold.opacity(0.5), radius: 6)
        }
        .padding(.horizontal, Spacing.m)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0x060B1C, opacity: 0.92)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(hex: 0xA8CBFF), lineWidth: 2))
        .shadow(color: Color(hex: 0x3D8BFF).opacity(0.6), radius: 8)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

#Preview {
    RootView()
        .preferredColorScheme(.dark)
}
