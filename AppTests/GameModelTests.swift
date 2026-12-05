import BallLockCore
import Foundation
import Testing
@testable import BallLock

@MainActor
final class FakeClock {
    var now = 1000.0
}

@MainActor
@Suite("GameModel")
struct GameModelTests {
    private func makeModel(level: Int = 1, clock: FakeClock) -> (GameModel, ProgressStore) {
        let defaults = UserDefaults(suiteName: "balllock.tests.\(UUID().uuidString)")!
        let store = ProgressStore(defaults: defaults)
        var progress = PlayerProgress()
        progress.level = level
        store.save(progress)
        return (GameModel(store: store, clock: { clock.now }), store)
    }

    @Test func startsAtTheSavedLevel() {
        let (model, _) = makeModel(level: 3, clock: FakeClock())
        #expect(model.session.level == 3)
        #expect(model.session.phase == .ready)
        #expect(model.overlay == nil)
        #expect(model.hud.level == 3 && model.hud.lives == 3)
    }

    @Test func threeEarlyTapsShowGameOverAfterADelay() {
        let clock = FakeClock()
        let (model, store) = makeModel(clock: clock)
        model.touchDown(at: 1000)
        #expect(model.session.phase == .playing)

        for t in [1000.01, 1000.02, 1000.03] {
            clock.now = t
            model.touchDown(at: t)
        }
        #expect(model.session.phase == .over)
        #expect(model.missCount == 3 && model.hud.lives == 0)

        model.tick(to: 1000.5)
        #expect(model.overlay == nil)
        model.tick(to: 1000.7)
        guard case let .over(summary)? = model.overlay else {
            Issue.record("Game over overlay was not shown")
            return
        }
        #expect(summary.level == 1 && summary.score == 0)
        #expect(store.load().level == 1)

        clock.now = 1001
        model.continueFromOverlay()
        #expect(model.overlay == nil)
        #expect(model.session.phase == .ready && model.hud.lives == 3)
    }

    @Test func touchesAreNeverJudgedInTheFuture() {
        let clock = FakeClock()
        let (model, _) = makeModel(clock: clock)
        model.touchDown(at: 1000)
        model.touchDown(at: 5000)
        #expect(model.session.simTime == 1000)
    }

    @Test func pauseFreezesTheNeedleUntilResumed() {
        let clock = FakeClock()
        let (model, _) = makeModel(clock: clock)
        model.touchDown(at: 1000)
        model.tick(to: 1000.016)
        model.pause()
        #expect(model.overlay == .paused)

        let needle = model.session.needleAngle
        model.tick(to: 1005)
        #expect(model.session.needleAngle == needle)
        model.touchDown(at: 1005)
        #expect(model.session.lives == 3)

        clock.now = 1010
        model.continueFromOverlay()
        #expect(model.overlay == nil)
        model.tick(to: 1010.016)
        #expect(abs(model.session.needleAngle - needle) < 0.05)
    }

    @Test func frameExtrapolatesTheNeedleWithoutMutating() {
        let clock = FakeClock()
        let (model, _) = makeModel(clock: clock)
        model.touchDown(at: 1000)
        let before = model.session.needleAngle
        let frame = model.frame(at: 1000.01)
        #expect(abs(frame.needleAngle - (before + 0.01 * model.session.speed)) < 1e-9)
        #expect(model.session.needleAngle == before)
        #expect(frame.balls.count == 4)
    }
}
