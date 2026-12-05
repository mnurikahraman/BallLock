import BallLockCore
import SwiftUI

/// Phase 2: the playable dial with HUD and overlays. Menu, splash and effects come in phase 3.
struct GameScreen: View {
    @State private var model = GameModel()
    @State private var touchActive = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            background

            VStack(spacing: Spacing.s) {
                HUDView(hud: model.hud, onPause: { model.pause() })
                stage
                ScoreBar(score: model.hud.score, combo: model.hud.combo)
            }
            .padding(.horizontal, Spacing.m)
            .padding(.vertical, Spacing.s)

            if let overlay = model.overlay {
                GameOverlayView(
                    overlay: overlay,
                    onContinue: { model.continueFromOverlay() },
                    onRestart: { model.restartLevel() }
                )
                .transition(.opacity)
            }
        }
        .animation(Motion.overlay, value: model.overlay)
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { model.pause() }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: model.hitCount)
        .sensoryFeedback(.error, trigger: model.missCount)
    }

    private var background: some View {
        RadialGradient(
            colors: [Palette.backgroundTop, Palette.backgroundMid, Palette.background],
            center: UnitPoint(x: 0.5, y: 0.45),
            startRadius: 0,
            endRadius: 560
        )
        .ignoresSafeArea()
    }

    /// The dial. The whole area is the button: a touch counts the moment the finger lands.
    private var stage: some View {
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
        .accessibilityHint(Text("İbre topun üzerindeyken dokun"))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction {
            model.touchDown(at: Date().timeIntervalSinceReferenceDate)
        }
    }
}

#Preview {
    GameScreen()
        .preferredColorScheme(.dark)
}
