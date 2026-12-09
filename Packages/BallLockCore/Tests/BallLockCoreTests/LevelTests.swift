import Testing
@testable import BallLockCore

@Suite("DialMath")
struct DialMathTests {
    @Test func wrapKeepsHalfOpenRange() {
        #expect(isClose(DialMath.wrap(0), 0))
        #expect(isClose(DialMath.wrap(.pi), -.pi))
        #expect(isClose(DialMath.wrap(-.pi), -.pi))
        #expect(isClose(DialMath.wrap(3 * .pi / 2), -.pi / 2))
        #expect(isClose(DialMath.wrap(-3 * .pi / 2), .pi / 2))
        #expect(isClose(DialMath.wrap(10 * DialMath.tau + 0.3), 0.3, 1e-9))
    }

    @Test func dialPointZeroIsTopAndClockwise() {
        let top = DialMath.dialPoint(0)
        #expect(isClose(top.x, 0) && isClose(top.y, -1))
        let right = DialMath.dialPoint(.pi / 2)
        #expect(isClose(right.x, 1) && isClose(right.y, 0))
    }
}

@Suite("LevelConfig matches the prototype")
struct LevelConfigTests {
    @Test func levelOne() {
        let c = LevelConfig(level: 1)
        #expect(isClose(c.speed, 1.4))
        #expect(c.speedRampPerHit == 0)
        #expect(isClose(c.maxSpeed, 1.68))
        #expect(isClose(c.hitWindow, 0.182))
        #expect(isClose(c.perfectWindow, 0.05824))
        #expect(isClose(c.minGap, 0.524))
        #expect(c.ballCount == 4)
    }

    @Test func levelFourStartsTheRamp() {
        let c = LevelConfig(level: 4)
        #expect(isClose(c.speed, 1.7))
        #expect(isClose(c.speedRampPerHit, 0.01))
        #expect(isClose(c.maxSpeed, 2.04))
        #expect(isClose(c.hitWindow, 0.204425))
        #expect(isClose(c.minGap, 0.56885))
        #expect(c.ballCount == 6)
    }

    @Test func levelNineHasNineBalls() {
        let c = LevelConfig(level: 9)
        #expect(isClose(c.speed, 2.2))
        #expect(isClose(c.hitWindow, 0.078 * 2.8))
        #expect(isClose(c.minGap, 0.078 * 5.6 + 0.16))
        #expect(c.ballCount == 9)
    }

    @Test func levelTwentyIsCappedByTheGap() {
        let c = LevelConfig(level: 20)
        #expect(isClose(c.speed, 3.0))
        #expect(isClose(c.speedRampPerHit, 0.035))
        #expect(isClose(c.maxSpeed, 3.4))
        #expect(isClose(c.hitWindow, 0.2184))
        #expect(isClose(c.perfectWindow, 0.069888))
        #expect(isClose(c.minGap, 0.748))
        #expect(c.ballCount == 7)
    }

    @Test func levelBelowOneIsTreatedAsOne() {
        #expect(LevelConfig(level: 0) == LevelConfig(level: 1))
    }

    @Test(arguments: 1...80)
    func invariantsHold(level: Int) {
        let c = LevelConfig(level: level)
        #expect((3...9).contains(c.ballCount))
        #expect(c.perfectWindow < c.hitWindow)
        #expect(c.speed <= c.maxSpeed && c.maxSpeed <= 3.4)
        #expect(2 * c.hitWindow < c.minGap)
        #expect(Double(c.ballCount) * c.minGap <= DialMath.tau * 0.86 + 1e-9)
    }
}

@Suite("LevelGenerator")
struct LevelGeneratorTests {
    @Test func firstLevelIsFourEvenBalls() {
        var rng = SeededGenerator(seed: 1)
        let layout = LevelGenerator.layout(for: LevelConfig(level: 1), using: &rng)
        #expect(layout.angles == LevelGenerator.firstLevelAngles)
        #expect(layout.direction == 1)
        let sorted = layout.angles.sorted()
        #expect(isClose(sorted[1] - sorted[0], .pi / 2))
    }

    @Test(arguments: [2, 3, 5, 9, 14, 25, 40])
    func ballsKeepTheMinimumGap(level: Int) {
        let config = LevelConfig(level: level)
        for seed in UInt64(0)..<50 {
            var rng = SeededGenerator(seed: seed)
            let angles = LevelGenerator.layout(for: config, using: &rng).angles
            #expect(angles.count == config.ballCount)
            let sorted = angles.sorted()
            for (i, a) in sorted.enumerated() {
                let next = i + 1 < sorted.count ? sorted[i + 1] : sorted[0] + DialMath.tau
                #expect(next - a >= config.minGap - 1e-9)
            }
        }
    }

    @Test func sameSeedSameLayout() {
        var a = SeededGenerator(seed: 42)
        var b = SeededGenerator(seed: 42)
        let config = LevelConfig(level: 12)
        #expect(LevelGenerator.layout(for: config, using: &a) == LevelGenerator.layout(for: config, using: &b))
    }

    @Test func directionIsClockwiseBeforeLevelSix() {
        for seed in UInt64(0)..<100 {
            var rng = SeededGenerator(seed: seed)
            #expect(LevelGenerator.layout(for: LevelConfig(level: 5), using: &rng).direction == 1)
        }
    }

    @Test func directionVariesFromLevelSix() {
        var directions = Set<Int>()
        for seed in UInt64(0)..<100 {
            var rng = SeededGenerator(seed: seed)
            directions.insert(LevelGenerator.layout(for: LevelConfig(level: 6), using: &rng).direction)
        }
        #expect(directions == [1, -1])
    }

    @Test func needleStartsInTheWidestGap() {
        #expect(isClose(LevelGenerator.needleStart(for: [0, 1, 2]), DialMath.wrap(2 + (DialMath.tau - 2) / 2)))
        #expect(isClose(LevelGenerator.needleStart(for: LevelGenerator.firstLevelAngles), -3 * .pi / 4))
        #expect(LevelGenerator.needleStart(for: []) == 0)
    }
}
