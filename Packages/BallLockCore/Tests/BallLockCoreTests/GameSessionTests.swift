import Testing
@testable import BallLockCore

@Suite("GameSession")
struct GameSessionTests {
    // Level 1: balls at 0, π/2, -π, -π/2; the needle starts at -3π/4 moving clockwise,
    // so the first ball it meets is index 3 (-π/2), π/4 away.

    @Test func readyWaitsForTheFirstTap() {
        var s = GameSession()
        s.start(level: 1, mode: .new, layout: LevelLayout(angles: LevelGenerator.firstLevelAngles, direction: 1))
        #expect(s.phase == .ready)
        let needle = s.needleAngle
        #expect(s.advance(to: 100).isEmpty)
        #expect(s.needleAngle == needle)
        #expect(s.tap(at: 100) == [.started])
        #expect(s.phase == .playing)
        #expect(s.lives == 3 && s.score == 0)
    }

    @Test func tapOnTheBallIsPerfect() {
        var s = startedLevelOne()
        let (_, events) = popNextBall(&s, now: 10)
        #expect(events == [.hit(ball: 3, points: 200, perfect: true, combo: 1)])
        #expect(!s.balls[3].isAlive)
        #expect(s.direction == -1)
        #expect(s.score == 200 && s.perfects == 1)
    }

    @Test func tapInsideTheWindowButNotPerfect() {
        var s = startedLevelOne()
        let offset = (s.config.perfectWindow + s.config.hitWindow) / 2
        let (_, events) = popNextBall(&s, now: 10, offset: offset)
        #expect(events == [.hit(ball: 3, points: 100, perfect: false, combo: 1)])
        #expect(s.perfects == 0)
    }

    @Test func earlyTapCostsALife() {
        var s = startedLevelOne()
        #expect(s.tap(at: 10.1) == [.miss(.early, ball: nil)])
        #expect(s.lives == 2 && s.combo == 0)
        #expect(s.aliveCount == 4)
    }

    @Test func ballSlippingPastIsMissedThenALateTapToo() {
        var s = startedLevelOne()
        let end = 10 + (Double.pi / 4 + s.config.hitWindow + 0.01) / s.speed
        #expect(play(&s, from: 10, to: end) == [.miss(.passed, ball: 3)])
        #expect(s.lives == 2)
        #expect(s.tap(at: end) == [.miss(.late, ball: nil)])
        #expect(s.lives == 1)
        #expect(s.direction == 1)
    }

    @Test func threeMissesEndTheGame() {
        var s = startedLevelOne()
        s.tap(at: 10.01)
        s.tap(at: 10.02)
        #expect(s.tap(at: 10.03) == [.miss(.early, ball: nil), .gameOver])
        #expect(s.phase == .over && s.lives == 0)
        #expect(s.tap(at: 10.04).isEmpty)
        #expect(s.advance(to: 11).isEmpty)
    }

    @Test func comboBuildsAndClearingPaysTheBonus() {
        var s = startedLevelOne()
        var t = 10.0
        var points: [Int] = []
        var last: [GameEvent] = []
        for _ in 0..<4 {
            let r = popNextBall(&s, now: t)
            t = r.time
            last = r.events
            if case let .hit(_, p, perfect, _) = r.events.first {
                #expect(perfect)
                points.append(p)
            }
        }
        #expect(points == [200, 220, 240, 260])
        #expect(last.last == .levelCleared(bonus: 700, stars: 3))
        #expect(s.phase == .cleared)
        #expect(s.score == 920 + 700)
        #expect(s.maxCombo == 4 && s.perfects == 4)
        #expect(s.tap(at: t + 1).isEmpty)
    }

    @Test func missResetsComboAndLowersStars() {
        var s = startedLevelOne()
        var t = 10.0
        t = popNextBall(&s, now: t).time
        #expect(s.combo == 1)
        t += 0.01
        s.tap(at: t)
        #expect(s.combo == 0 && s.lives == 2)
        var events: [GameEvent] = []
        for _ in 0..<3 {
            let r = popNextBall(&s, now: t)
            t = r.time
            events += r.events
        }
        #expect(events.first == .hit(ball: 2, points: 200, perfect: true, combo: 1))
        #expect(events.last == .levelCleared(bonus: 250 + 2 * 150, stars: 2))
    }

    @Test func tapIsJudgedAtMostAFewMillisecondsInThePast() {
        var s = startedLevelOne()
        play(&s, from: 10, to: 10.5)
        let needle = s.needleAngle
        s.tap(at: 9)
        #expect(isClose(s.simTime, 10.5 - GameSession.maxTapRewind))
        #expect(isClose(s.needleAngle, DialMath.wrap(needle - GameSession.maxTapRewind * 1.4)))
    }

    @Test func longFramesAreClampedNotSimulated() {
        var s = startedLevelOne()
        let needle = s.needleAngle
        #expect(s.advance(to: 11).isEmpty)
        #expect(isClose(s.needleAngle, needle + GameSession.maxStep * 1.4))
    }

    @Test func resumeSkipsThePausedTime() {
        var s = startedLevelOne()
        play(&s, from: 10, to: 10.2)
        let needle = s.needleAngle
        s.resume(at: 500)
        s.advance(to: 500.01)
        #expect(isClose(s.needleAngle, needle + 0.01 * 1.4))
        #expect(s.lives == 3)
    }

    @Test func hitWindowHighlightFollowsTheNeedle() {
        var s = startedLevelOne()
        #expect(!s.isInHitWindow(s.balls[3]))
        play(&s, from: 10, to: 10 + (Double.pi / 4) / s.speed)
        #expect(s.isInHitWindow(s.balls[3]))
    }

    @Test func startModesHandleTheScore() {
        var rng = SeededGenerator(seed: 7)
        var s = startedLevelOne()
        var t = 10.0
        for _ in 0..<4 { t = popNextBall(&s, now: t).time }
        #expect(s.score == 1620)

        s.start(level: 2, mode: .next, using: &rng)
        #expect(s.score == 1620 && s.levelStartScore == 1620 && s.level == 2)
        s.tap(at: 0)
        popNextBall(&s, now: 0)
        #expect(s.score > 1620)

        s.start(level: 2, mode: .restart, using: &rng)
        #expect(s.score == 1620 && s.lives == 3 && s.phase == .ready)
        #expect(s.maxCombo == 4)

        s.start(level: 1, mode: .new, using: &rng)
        #expect(s.score == 0 && s.maxCombo == 0)
    }

    @Test func speedRampsAfterEachHitFromLevelFour() {
        var rng = SeededGenerator(seed: 3)
        var s = GameSession()
        s.start(level: 4, mode: .new, using: &rng)
        s.tap(at: 0)
        popNextBall(&s, now: 0)
        #expect(isClose(s.speed, s.config.speed * 1.01))
    }

    @Test func rampStopsAtTheLevelMaximum() {
        var rng = SeededGenerator(seed: 11)
        var s = GameSession()
        s.start(level: 20, mode: .new, using: &rng)
        #expect(s.balls.count == 7)
        s.tap(at: 0)
        var t = 0.0
        var events: [GameEvent] = []
        while s.phase == .playing {
            let r = popNextBall(&s, now: t)
            t = r.time
            events += r.events
        }
        #expect(s.phase == .cleared)
        #expect(!events.contains { if case .miss = $0 { true } else { false } })
        #expect(isClose(s.speed, 3.4))
    }
}
