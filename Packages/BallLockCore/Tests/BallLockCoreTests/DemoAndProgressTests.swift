import Foundation
import Testing
@testable import BallLockCore

@Suite("DemoPlayer")
struct DemoPlayerTests {
    @Test func popsEveryBallAndStartsNewRounds() {
        var rng = SeededGenerator(seed: 5)
        var demo = DemoPlayer(using: &rng)
        let firstRound = demo.balls.count
        #expect((4...5).contains(firstRound))

        var pops = 0
        let dt = 1.0 / 60
        for _ in 0..<(60 * 30) {
            let before = demo.direction
            if let i = demo.update(dt: dt, using: &rng) {
                pops += 1
                #expect(!demo.balls[i].isAlive)
                #expect(demo.direction == -before)
                #expect(demo.spawnProgress(ofBall: i) == 1)
            }
        }
        #expect(pops > firstRound)
    }

    @Test func ballsGrowInOneAfterAnother() {
        var rng = SeededGenerator(seed: 9)
        var demo = DemoPlayer(using: &rng)
        #expect(demo.spawnProgress(ofBall: 0) == 0)
        demo.update(dt: 0.1, using: &rng)
        #expect(demo.spawnProgress(ofBall: 0) > demo.spawnProgress(ofBall: 1))
        demo.update(dt: 1, using: &rng)
        #expect(demo.spawnProgress(ofBall: 3) == 1)
    }
}

@Suite("PlayerProgress")
struct PlayerProgressTests {
    @Test func clearingALevelUnlocksTheNext() {
        var p = PlayerProgress()
        p.levelCleared(3)
        #expect(p.level == 4 && p.bestLevel == 4)
        p.level = 1
        p.levelCleared(1)
        #expect(p.level == 2 && p.bestLevel == 4)
    }

    @Test func levelStarsKeepTheBestAndUnlockUpToBestLevel() {
        var p = PlayerProgress()
        p.levelCleared(1, stars: 2)
        p.levelCleared(1, stars: 1)
        p.levelCleared(2, stars: 3)
        #expect(p.stars(for: 1) == 2 && p.stars(for: 2) == 3 && p.stars(for: 3) == 0)
        #expect(p.isUnlocked(3) && !p.isUnlocked(4) && !p.isUnlocked(0))
    }

    @Test func resetKeepsTheWelcomeFlag() {
        var p = PlayerProgress()
        p.welcomeSeen = true
        p.levelCleared(4, stars: 3)
        p.resetProgress()
        #expect(p.welcomeSeen && p.levelStars.isEmpty && p.bestLevel == 1)
    }

    @Test func recordOnlyReportsHigherScores() {
        var p = PlayerProgress()
        let first = p.record(score: 500, maxCombo: 3)
        let equal = p.record(score: 500, maxCombo: 7)
        let lower = p.record(score: 100, maxCombo: 1)
        #expect(first && !equal && !lower)
        #expect(p.highScore == 500 && p.bestCombo == 7)
    }

    @Test func resetKeepsSettings() {
        var p = PlayerProgress()
        p.soundOn = false
        p.highScore = 900
        p.level = 8
        p.registerPop()
        p.resetProgress()
        #expect(p.highScore == 0 && p.level == 1 && p.totalPops == 0)
        #expect(p.soundOn == false && p.vibrationOn == true)
    }

    @Test func roundTripsThroughJSON() throws {
        var p = PlayerProgress()
        p.highScore = 1234
        p.levelCleared(5, stars: 2)
        p.welcomeSeen = true
        p.vibrationOn = false
        let data = try JSONEncoder().encode(p)
        #expect(try JSONDecoder().decode(PlayerProgress.self, from: data) == p)
    }

    @Test func missingKeysFallBackToDefaults() throws {
        let data = Data(#"{"highScore": 77, "level": 0}"#.utf8)
        let p = try JSONDecoder().decode(PlayerProgress.self, from: data)
        #expect(p.highScore == 77)
        #expect(p.level == 1 && p.bestLevel == 1)
        #expect(p.soundOn && p.vibrationOn)
    }
}
