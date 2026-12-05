import Testing
@testable import BallLockCore

/// Level 1 geometry with chosen kinds: balls at 0, π/2, π, 3π/2; the needle starts at -3π/4
/// moving clockwise, so the first ball it meets is index 3.
private func started(kinds: [BallKind], ringSpin: Double = 0, isBoss: Bool = false, at t0: Double = 10) -> GameSession {
    var s = GameSession()
    s.start(level: 1, mode: .new, layout: LevelLayout(
        angles: LevelGenerator.firstLevelAngles, direction: 1, kinds: kinds, ringSpin: ringSpin, isBoss: isBoss
    ))
    s.tap(at: t0)
    return s
}

private func misses(_ events: [GameEvent]) -> [GameEvent] {
    events.filter { if case .miss = $0 { true } else { false } }
}

@Suite("Special balls")
struct SpecialBallTests {
    @Test func goldPaysDoublePoints() {
        var s = started(kinds: [.normal, .normal, .normal, .gold])
        let (_, events) = popNextBall(&s, now: 10)
        #expect(events == [.hit(ball: 3, points: 400, perfect: true, combo: 1)])
    }

    @Test func normalBallPaysNormalPoints() {
        var s = started(kinds: [.gold, .gold, .gold, .normal])
        let (_, events) = popNextBall(&s, now: 10)
        #expect(events == [.hit(ball: 3, points: 200, perfect: true, combo: 1)])
    }

    @Test func iceSlowsTheNeedleForAWhile() {
        var s = started(kinds: [.normal, .normal, .normal, .ice])
        #expect(!s.isSlowed && s.currentSpeed == s.speed)
        let (t, _) = popNextBall(&s, now: 10)
        #expect(s.isSlowed)
        #expect(isClose(s.currentSpeed, s.speed * GameSession.iceSlowFactor))
        #expect(isClose(s.slowRemaining(at: t), 1))
        play(&s, from: t, to: t + GameSession.iceDuration + 0.01)
        #expect(!s.isSlowed && s.currentSpeed == s.speed)
        #expect(s.slowRemaining(at: t + GameSession.iceDuration) == 0)
    }

    @Test func doubleBallNeedsTwoHitsAndIsNotMissedRightAfterTheFirst() {
        var s = started(kinds: [.normal, .normal, .normal, .double])
        var (t, events) = popNextBall(&s, now: 10)
        #expect(events == [.hit(ball: 3, points: 200, perfect: true, combo: 1)])
        #expect(s.balls[3].isAlive && s.balls[3].isCracked && s.balls[3].isGuarded)
        #expect(s.aliveCount == 4 && s.direction == -1)

        // The needle moves away from the cracked ball: no "KAÇTI!".
        let away = play(&s, from: t, to: t + 0.5)
        #expect(misses(away).isEmpty)
        #expect(!s.balls[3].isGuarded)
        t += 0.5

        // Pop everything else, then the cracked ball goes too.
        var all: [GameEvent] = []
        while s.phase == .playing {
            let r = popNextBall(&s, now: t)
            t = r.time
            all += r.events
        }
        #expect(misses(all).isEmpty)
        #expect(!s.balls[3].isAlive)
        #expect(s.phase == .cleared)
    }

    @Test func quickSecondTapDoesNotHitTheCrackedBall() {
        var s = started(kinds: [.normal, .normal, .normal, .double])
        let (t, _) = popNextBall(&s, now: 10)
        let events = s.tap(at: t + 0.01)
        #expect(events == [.miss(.early, ball: nil)] || events == [.miss(.late, ball: nil)])
        #expect(s.balls[3].isAlive)
    }

    @Test func tappingABombCostsALifeAndKeepsTheDirection() {
        var s = started(kinds: [.normal, .normal, .normal, .bomb])
        #expect(s.aliveCount == 3)
        // Aim at the bomb itself.
        let target = 10 + (Double.pi / 4) / s.speed
        play(&s, from: 10, to: target)
        #expect(s.tap(at: target) == [.miss(.bomb, ball: 3)])
        #expect(!s.balls[3].isAlive && s.lives == 2 && s.combo == 0 && s.direction == 1)
    }

    @Test func passingABombIsFineAndBombsAreDefusedOnClear() {
        var s = started(kinds: [.bomb, .normal, .normal, .bomb])
        let passed = play(&s, from: 10, to: 10 + (Double.pi / 4 + 0.4) / s.speed)
        #expect(misses(passed).isEmpty && s.lives == 3)
        var t = 10 + (Double.pi / 4 + 0.4) / s.speed
        var events: [GameEvent] = []
        while s.phase == .playing {
            let r = popNextBall(&s, now: t)
            t = r.time
            events += r.events
        }
        #expect(misses(events).isEmpty)
        #expect(events.last == .levelCleared(bonus: 700, stars: 3))
        #expect(s.balls.allSatisfy { !$0.isAlive })
    }

    @Test func specialsStartAtLevelThreeAndIntroduceTheirKind() {
        for seed in UInt64(0)..<40 {
            var rng = SeededGenerator(seed: seed)
            #expect(LevelGenerator.layout(for: LevelConfig(level: 2), using: &rng).kinds.allSatisfy { $0 == .normal })
            for kind in BallKind.allCases {
                guard let level = kind.introLevel else { continue }
                var r = SeededGenerator(seed: seed)
                #expect(LevelGenerator.layout(for: LevelConfig(level: level), using: &r).kinds.contains(kind), "\(kind) at \(level)")
            }
        }
    }

    @Test(arguments: [3, 4, 6, 8, 9, 13, 19, 31, 57])
    func specialsKeepEnoughTargets(level: Int) {
        let config = LevelConfig(level: level)
        for seed in UInt64(0)..<60 {
            var rng = SeededGenerator(seed: seed)
            let kinds = LevelGenerator.layout(for: config, using: &rng).kinds
            let bombs = kinds.filter { $0 == .bomb }.count
            #expect(kinds.count == config.ballCount)
            #expect(bombs <= SpecialBalls.maxBombs)
            #expect(kinds.count - bombs >= SpecialBalls.minTargets)
            #expect(kinds.filter { $0 != .normal }.count == SpecialBalls.count(level: level, ballCount: config.ballCount))
            let allowed = Set(SpecialBalls.unlocked(at: level) + [.normal])
            #expect(kinds.allSatisfy { allowed.contains($0) })
        }
    }

    @Test func introLevelsAvoidBossLevels() {
        for kind in BallKind.allCases {
            if let level = kind.introLevel { #expect(!BossLock.isBoss(level: level)) }
        }
        #expect(BallKind.introduced(at: 3) == .gold)
        #expect(BallKind.introduced(at: 2) == nil)
    }
}

@Suite("Boss locks and the turning ring")
struct BossTests {
    @Test func everyFifthLevelIsABoss() {
        #expect((1...12).filter { BossLock.isBoss(level: $0) } == [5, 10])
        #expect(BossLock.pattern(for: 5) == .wheel)
        #expect(BossLock.pattern(for: 10) == .crown)
        #expect(BossLock.pattern(for: 15) == .twins)
        #expect(BossLock.pattern(for: 20) == .minefield)
        #expect(BossLock.pattern(for: 25) == .wheel)
    }

    @Test(arguments: [5, 10, 15, 20, 25, 30, 35, 40, 60])
    func bossLayoutsKeepTheRules(level: Int) {
        let config = LevelConfig(level: level)
        for seed in UInt64(0)..<30 {
            var rng = SeededGenerator(seed: seed)
            let layout = LevelGenerator.layout(for: config, using: &rng)
            #expect(layout.isBoss && layout.ringSpin != 0)
            #expect(abs(layout.ringSpin) < config.speed * GameSession.iceSlowFactor)
            #expect(layout.angles.count == config.ballCount)
            let targets = layout.kinds.filter(\.isTarget).count
            #expect(targets >= SpecialBalls.minTargets)
            let sorted = layout.angles.sorted()
            for (i, a) in sorted.enumerated() {
                let next = i + 1 < sorted.count ? sorted[i + 1] : sorted[0] + DialMath.tau
                #expect(next - a >= config.minGap - 1e-9)
            }
            switch BossLock.pattern(for: level) {
            case .wheel: #expect(layout.kinds.allSatisfy { $0 == .normal })
            case .crown: #expect(layout.kinds.contains(.gold))
            case .twins: #expect(layout.kinds.contains(.double))
            case .minefield: #expect(layout.kinds.contains(.bomb))
            }
        }
    }

    @Test func spinAlternatesDirection() {
        #expect(BossLock.ringSpin(for: LevelConfig(level: 5)) > 0)
        #expect(BossLock.ringSpin(for: LevelConfig(level: 10)) < 0)
    }

    @Test func turningRingMovesBallsAndNeedleTogether() {
        var s = started(kinds: [], ringSpin: 0.3)
        let needleWorld = s.worldNeedleAngle
        let ballWorld = s.worldAngle(of: s.balls[0])
        play(&s, from: 10, to: 10.5)
        #expect(isClose(s.ringAngle, 0.15, 1e-9))
        #expect(isClose(s.worldAngle(of: s.balls[0]), DialMath.wrap(ballWorld + 0.15), 1e-9))
        // On screen the needle still turns at its own speed.
        #expect(isClose(s.worldNeedleAngle, DialMath.wrap(needleWorld + 0.5 * s.speed), 1e-9))
    }

    @Test func aBossCanBeClearedWithoutMissesAndPaysDoubleBonus() {
        var s = started(kinds: [], ringSpin: -0.3, isBoss: true)
        var t = 10.0
        var events: [GameEvent] = []
        while s.phase == .playing {
            let r = popNextBall(&s, now: t)
            t = r.time
            events += r.events
        }
        #expect(misses(events).isEmpty)
        #expect(events.last == .levelCleared(bonus: 700 * BossLock.bonusMultiplier, stars: 3))
    }

    @Test func chaptersAreTenLevelsLong() {
        #expect(LevelConfig(level: 1).chapter == 0)
        #expect(LevelConfig(level: 10).chapter == 0)
        #expect(LevelConfig(level: 11).chapter == 1)
        #expect(LevelConfig(level: 47).chapter == 4)
    }
}

@Suite("Daily lock")
struct DailyLockTests {
    @Test func dayNumbersFollowTheCalendar() {
        #expect(DailyLock.dayNumber(year: 2000, month: 1, day: 1) == 0)
        #expect(DailyLock.dayNumber(year: 2000, month: 3, day: 1) == 60)
        #expect(DailyLock.dayNumber(year: 2001, month: 1, day: 1) == 366)
        #expect(DailyLock.dayNumber(year: 2026, month: 12, day: 6) - DailyLock.dayNumber(year: 2026, month: 12, day: 5) == 1)
        #expect(DailyLock.dayNumber(year: 2027, month: 1, day: 1) - DailyLock.dayNumber(year: 2026, month: 12, day: 31) == 1)
        #expect(DailyLock.dayNumber(year: 1999, month: 12, day: 31) == -1)
    }

    @Test func sameDaySameLockOtherDayOtherLock() {
        let day = DailyLock.dayNumber(year: 2026, month: 12, day: 6)
        #expect(DailyLock.layout(forDay: day) == DailyLock.layout(forDay: day))
        #expect(DailyLock.layout(forDay: day) != DailyLock.layout(forDay: day + 1))
    }

    @Test func dailyLevelsStayInRangeAndTurn() {
        for day in 9000..<9030 {
            #expect(DailyLock.levelRange.contains(DailyLock.level(forDay: day)))
            let layout = DailyLock.layout(forDay: day)
            #expect(layout.ringSpin != 0)
            #expect(layout.angles.count == LevelConfig(level: DailyLock.level(forDay: day)).ballCount)
        }
        #expect(DailyLock.levelRange.contains(DailyLock.level(forDay: -5)))
    }

    @Test func streakGrowsOnConsecutiveClearsAndBreaksOnAGap() {
        var p = PlayerProgress()
        #expect(p.dailyResult(on: 100) == nil)
        let first = p.recordDaily(day: 100, score: 900, stars: 0)
        #expect(first)
        #expect(p.dailyStreak(on: 100) == 0)
        let lower = p.recordDaily(day: 100, score: 500, stars: 2)
        #expect(!lower)
        #expect(p.dailyResult(on: 100)?.score == 900 && p.dailyResult(on: 100)?.stars == 2)
        #expect(p.dailyStreak(on: 100) == 1)
        p.recordDaily(day: 100, score: 1000, stars: 3)
        #expect(p.dailyStreak(on: 100) == 1, "one clear per day counts")
        p.recordDaily(day: 101, score: 10, stars: 1)
        #expect(p.dailyStreak(on: 101) == 2 && p.dailyStreak(on: 102) == 2)
        #expect(p.dailyResult(on: 101)?.score == 10 && p.dailyResult(on: 101)?.stars == 1)
        #expect(p.dailyStreak(on: 103) == 0, "a missed day breaks the streak")
        p.recordDaily(day: 104, score: 10, stars: 1)
        #expect(p.dailyStreak(on: 104) == 1 && p.bestDailyStreak == 2)
    }
}
