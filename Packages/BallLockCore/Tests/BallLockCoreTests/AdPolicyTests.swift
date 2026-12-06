import Testing
@testable import BallLockCore

@Suite("Ad policy and revive")
struct AdPolicyTests {
    @Test func interstitialWaitsForEnoughGameOversAndTime() {
        #expect(AdPolicy.shouldShowInterstitial(gameOversSinceLastAd: 3, secondsSinceLastAd: 200, bestLevel: 6, adsRemoved: false))
        #expect(!AdPolicy.shouldShowInterstitial(gameOversSinceLastAd: 2, secondsSinceLastAd: 200, bestLevel: 6, adsRemoved: false))
        #expect(!AdPolicy.shouldShowInterstitial(gameOversSinceLastAd: 5, secondsSinceLastAd: 60, bestLevel: 6, adsRemoved: false))
    }

    @Test func newPlayersAndBuyersSeeNoInterstitials() {
        #expect(!AdPolicy.shouldShowInterstitial(gameOversSinceLastAd: 9, secondsSinceLastAd: 999, bestLevel: 3, adsRemoved: false))
        #expect(!AdPolicy.shouldShowInterstitial(gameOversSinceLastAd: 9, secondsSinceLastAd: 999, bestLevel: 20, adsRemoved: true))
        #expect(AdPolicy.shouldShowInterstitial(gameOversSinceLastAd: 9, secondsSinceLastAd: .infinity, bestLevel: 4, adsRemoved: false))
    }

    @Test func aCampaignRunCanBeContinuedOnceAndTheDailyNever() {
        #expect(AdPolicy.canRevive(revivesUsed: 0, isDaily: false))
        #expect(!AdPolicy.canRevive(revivesUsed: 1, isDaily: false))
        #expect(!AdPolicy.canRevive(revivesUsed: 0, isDaily: true))
        #expect(AdPolicy.reviveNeedsAd(adsRemoved: false))
        #expect(!AdPolicy.reviveNeedsAd(adsRemoved: true))
    }

    @Test func reviveKeepsTheLevelScoreAndBallsAndWaitsForATap() {
        var session = GameSession()
        var rng = SeededGenerator(seed: 7)
        session.start(level: 2, mode: .new, using: &rng)
        var t = 100.0
        session.tap(at: t)
        let first = popNextBall(&session, now: t)
        t = first.time
        let score = session.score
        let alive = session.aliveCount
        // Three early taps, far from any ball, end the run.
        var events: [GameEvent] = []
        for _ in 0..<GameSession.startingLives {
            t += 0.001
            events += session.tap(at: t)
            if session.phase == .over { break }
        }
        #expect(session.phase == .over)
        #expect(events.contains(.gameOver))

        session.revive()
        #expect(session.phase == .ready)
        #expect(session.lives == AdPolicy.reviveLives)
        #expect(session.score == score)
        #expect(session.aliveCount == alive)
        #expect(session.level == 2)
        #expect(session.combo == 0)

        #expect(session.tap(at: t + 1) == [.started])
        #expect(session.phase == .playing)
    }

    @Test func reviveDoesNothingWhileTheRunIsAlive() {
        var session = GameSession()
        var rng = SeededGenerator(seed: 3)
        session.start(level: 1, mode: .new, using: &rng)
        session.tap(at: 10)
        session.revive(lives: 5)
        #expect(session.phase == .playing)
        #expect(session.lives == GameSession.startingLives)
    }
}
