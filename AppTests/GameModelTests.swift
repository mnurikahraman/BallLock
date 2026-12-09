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
    private struct Harness {
        let model: GameModel
        let store: ProgressStore
        let sound: MutedSound
        let clock: FakeClock
        let ads: FakeAds
        let purchases: FakePurchases
        let leaderboards: FakeLeaderboards
    }

    private func makeHarness(level: Int = 1, configure: (inout PlayerProgress) -> Void = { _ in }) -> Harness {
        let defaults = UserDefaults(suiteName: "balllock.tests.\(UUID().uuidString)")!
        let store = ProgressStore(defaults: defaults)
        var progress = PlayerProgress()
        progress.level = level
        progress.welcomeSeen = true
        configure(&progress)
        store.save(progress)
        let clock = FakeClock()
        let sound = MutedSound()
        let ads = FakeAds()
        let purchases = FakePurchases()
        let leaderboards = FakeLeaderboards()
        let model = GameModel(
            store: store, sound: sound, ads: ads, purchases: purchases, leaderboards: leaderboards,
            clock: { clock.now }
        )
        return Harness(model: model, store: store, sound: sound, clock: clock, ads: ads, purchases: purchases, leaderboards: leaderboards)
    }

    /// Splash → menu → BAŞLA → first tap.
    private func startedGame(level: Int = 1) -> Harness {
        let h = makeHarness(level: level)
        h.model.finishSplash()
        h.model.play()
        h.model.touchDown(at: h.clock.now)
        return h
    }

    // MARK: - Flow

    @Test func splashLeadsToTheMenuShowingTheSavedLevel() {
        let h = makeHarness(level: 4)
        #expect(h.model.screen == .splash)
        h.model.finishSplash()
        #expect(h.model.screen == .menu)
        #expect(h.model.hud.level == 4)
        #expect(h.model.hud.ballsLeft == LevelConfig(level: 4).ballCount)
        h.model.touchDown(at: 1000)
        #expect(h.model.session.phase == .ready, "menu touches must not reach the game")
    }

    @Test func startContinuesFromTheSavedLevel() {
        let h = makeHarness(level: 3)
        h.model.finishSplash()
        h.model.play()
        #expect(h.model.screen == .game)
        #expect(h.model.session.level == 3 && h.model.session.phase == .ready)
        #expect(h.model.hud.lives == 3)
    }

    @Test func playFromLevelOneResetsTheContinueLevel() {
        let h = makeHarness(level: 7)
        h.model.finishSplash()
        h.model.playFromLevelOne()
        #expect(h.model.session.level == 1)
        #expect(h.store.load().level == 1)
    }

    @Test func menuDemoKeepsMoving() {
        let h = makeHarness()
        h.model.finishSplash()
        let start = h.model.demo.needleAngle
        h.model.tick(to: 1000)
        for k in 1...30 { h.model.tick(to: 1000 + Double(k) / 60) }
        #expect(h.model.demo.needleAngle != start)
        #expect(h.model.frame(at: 1000.5).readyLevel == nil)
    }

    // MARK: - Game

    @Test func threeEarlyTapsShowGameOverAfterADelay() {
        let h = startedGame()
        #expect(h.model.session.phase == .playing)

        for t in [1000.01, 1000.02, 1000.03] {
            h.clock.now = t
            h.model.touchDown(at: t)
        }
        #expect(h.model.session.phase == .over)
        #expect(h.model.missCount == 3 && h.model.hud.lives == 0)
        #expect(h.sound.played.filter { $0 == .miss }.count == 3)

        h.model.tick(to: 1000.5)
        #expect(h.model.overlay == nil)
        h.model.tick(to: 1000.7)
        guard case let .over(summary)? = h.model.overlay else {
            Issue.record("Game over overlay was not shown")
            return
        }
        #expect(summary.level == 1 && summary.score == 0)
        #expect(h.sound.played.last == .gameOver)

        h.clock.now = 1001
        h.model.continueFromOverlay()
        #expect(h.model.overlay == nil)
        #expect(h.model.session.phase == .ready && h.model.hud.lives == 3)
    }

    @Test func missesShakeUnlessReduceMotion() {
        let h = startedGame()
        h.clock.now = 1000.01
        h.model.touchDown(at: 1000.01)
        #expect(h.model.effects.shake == 1 && h.model.effects.redFlash == 1)

        let calm = startedGame()
        calm.model.setReduceMotion(true)
        calm.clock.now = 1000.01
        calm.model.touchDown(at: 1000.01)
        #expect(calm.model.effects.shake == 0 && calm.model.effects.redFlash == 0.5)
    }

    @Test func touchesAreNeverJudgedInTheFuture() {
        let h = startedGame()
        h.model.touchDown(at: 5000)
        #expect(h.model.session.simTime == 1000)
    }

    @Test func pauseFreezesTheNeedleUntilResumed() {
        let h = startedGame()
        h.model.tick(to: 1000.016)
        h.model.pause()
        #expect(h.model.overlay == .paused)

        let needle = h.model.session.needleAngle
        h.model.tick(to: 1005)
        #expect(h.model.session.needleAngle == needle)
        h.model.touchDown(at: 1005)
        #expect(h.model.session.lives == 3)

        h.clock.now = 1010
        h.model.continueFromOverlay()
        #expect(h.model.overlay == nil)
        h.model.tick(to: 1010.016)
        #expect(abs(h.model.session.needleAngle - needle) < 0.05)
    }

    @Test func settingsFromPauseReturnToThePauseCard() {
        let h = startedGame()
        h.model.pause()
        h.model.openSheet(.settings)
        #expect(h.model.sheet == .settings && h.model.overlay == .paused)
        h.model.touchDown(at: 1000)
        #expect(h.model.session.lives == 3)
        h.model.closeSheet()
        #expect(h.model.sheet == nil && h.model.overlay == .paused)
        h.model.goToMenu()
        #expect(h.model.screen == .menu && h.model.overlay == nil)
    }

    @Test func frameExtrapolatesTheNeedleWithoutMutating() {
        let h = startedGame()
        let before = h.model.session.needleAngle
        let frame = h.model.frame(at: 1000.01)
        #expect(abs(frame.needleAngle - (before + 0.01 * h.model.session.speed)) < 1e-9)
        #expect(h.model.session.needleAngle == before)
        #expect(frame.balls.count == 4)
    }

    // MARK: - Phase 4

    /// Ticks the clock and taps each poppable ball as the needle reaches it, until the level ends.
    private func clearCurrentLevel(_ h: Harness) -> Double {
        var t = h.clock.now
        for _ in 0..<20_000 where h.model.session.phase == .playing {
            t += 1.0 / 120
            h.clock.now = t
            h.model.tick(to: t)
            let s = h.model.session
            let ready = s.balls.contains {
                $0.isAlive && !$0.isGuarded && $0.kind.isTarget && abs(s.signedDistance(to: $0)) <= s.config.perfectWindow * 0.5
            }
            if ready { h.model.touchDown(at: t) }
        }
        return t
    }

    @Test func clearingABossOpensTheLockAndAnnouncesTheNextVault() {
        let h = startedGame(level: 10)
        #expect(h.model.session.isBoss && h.model.session.ringSpin != 0)
        #expect(h.model.theme.index == 0)
        #expect(h.model.lockOpen(at: h.clock.now + 1) == 0)
        let t = clearCurrentLevel(h)
        #expect(h.model.session.phase == .cleared)
        #expect(h.model.missCount == 0)
        #expect(h.sound.played.contains(.unlock) && h.sound.played.contains(.gold))
        #expect(h.model.lockOpen(at: t + GameModel.lockOpenDuration + 0.01) == 1)
        #expect(h.model.frame(at: t + 0.35).lockOpen > 0)

        h.model.tick(to: t + 0.6)
        h.model.tick(to: t + GameModel.clearedOverlayDelay + 0.01)
        guard case let .cleared(summary)? = h.model.overlay else {
            Issue.record("Cleared overlay was not shown")
            return
        }
        #expect(summary.isBoss && summary.newTheme == VaultTheme.forChapter(1).name)
        h.model.continueFromOverlay()
        #expect(h.model.session.level == 11 && h.model.theme.index == 1)
        #expect(h.model.lockOpen(at: h.clock.now) == 1, "the shackle starts open and slams shut")
        #expect(h.model.lockOpen(at: h.clock.now + GameModel.lockCloseDuration + 0.01) == 0)
    }

    @Test func dailyLockIsSharedAndKeepsTheCampaignApart() {
        let h = makeHarness(level: 3)
        h.model.finishSplash()
        h.model.playDaily()
        let day = h.model.today()
        #expect(h.model.runMode == .daily(day: day))
        #expect(h.model.session.level == DailyLock.level(forDay: day))
        #expect(h.model.session.balls.map(\.angle) == DailyLock.layout(forDay: day).angles)
        #expect(h.model.hud.isDaily)
        #expect(h.model.frame(at: h.clock.now).readyIntro != nil)

        h.model.touchDown(at: h.clock.now)
        for t in [1000.01, 1000.02, 1000.03] {
            h.clock.now = t
            h.model.touchDown(at: t)
        }
        h.model.tick(to: 1001)
        guard case let .over(summary)? = h.model.overlay else {
            Issue.record("Game over overlay was not shown")
            return
        }
        #expect(summary.isDaily && !summary.isNewRecord)
        #expect(h.store.load().dailyResult(on: day)?.stars == 0)
        #expect(h.store.load().level == 3 && h.store.load().highScore == 0)

        h.model.goToMenu()
        #expect(h.model.runMode == .campaign)
    }

    @Test func todayFollowsTheClock() {
        let h = makeHarness()
        let first = h.model.today()
        h.clock.now += 86_400
        #expect(h.model.today() == first + 1)
    }

    // MARK: - Phase 5: ads, purchase, Game Center

    /// Three early taps end the run; the game-over card appears after its delay.
    private func loseRun(_ h: Harness) {
        for _ in 0..<3 {
            h.clock.now += 0.01
            h.model.touchDown(at: h.clock.now)
        }
        h.clock.now += 1
        h.model.tick(to: h.clock.now)
    }

    private func isOver(_ h: Harness) -> Bool {
        if case .over = h.model.overlay { return true }
        return false
    }

    @Test func aRewardedAdContinuesTheRunOnceWithTheScoreKept() async {
        let h = startedGame(level: 4)
        loseRun(h)
        #expect(isOver(h))
        #expect(h.model.canRevive && h.model.reviveNeedsAd)
        let score = h.model.session.score

        await h.model.revive()
        #expect(h.ads.rewardedShown == 1)
        #expect(h.model.overlay == nil)
        #expect(h.model.session.phase == .ready && h.model.session.lives == 1)
        #expect(h.model.session.level == 4 && h.model.session.score == score)
        #expect(h.model.hud.lives == 1)

        h.model.touchDown(at: h.clock.now)
        loseRun(h)
        #expect(isOver(h))
        #expect(!h.model.canRevive, "one continue per run")
        await h.model.revive()
        #expect(h.ads.rewardedShown == 1 && isOver(h))

        h.model.continueFromOverlay()
        #expect(h.model.canRevive, "a new run gets its continue back")
    }

    @Test func aSkippedRewardedAdDoesNotContinue() async {
        let h = startedGame()
        h.ads.rewardEarned = false
        loseRun(h)
        await h.model.revive()
        #expect(isOver(h) && h.model.reviveUnavailable)
        #expect(h.model.revivesUsed == 0)
    }

    @Test func theDailyLockCannotBeContinued() {
        let h = makeHarness()
        h.model.finishSplash()
        h.model.playDaily()
        h.model.touchDown(at: h.clock.now)
        loseRun(h)
        #expect(isOver(h) && !h.model.canRevive)
    }

    @Test func interstitialsFollowThePolicyWhenLeavingGameOver() async {
        let h = makeHarness(level: 5) { $0.bestLevel = 5 }
        h.model.finishSplash()
        h.clock.now += AdPolicy.interstitialCooldown
        for round in 1...AdPolicy.interstitialEvery {
            h.model.play()
            h.model.touchDown(at: h.clock.now)
            loseRun(h)
            #expect(isOver(h))
            h.model.leaveToMenu()
            if round < AdPolicy.interstitialEvery {
                #expect(h.model.screen == .menu && !h.model.showingAd)
            }
        }
        #expect(h.model.showingAd)
        for _ in 0..<20 where h.model.showingAd { await Task.yield() }
        #expect(h.ads.interstitialsShown == 1)
        #expect(h.model.screen == .menu && !h.model.showingAd)
    }

    @Test func buyingRemoveAdsMakesTheContinueFreeAndStopsInterstitials() async {
        let h = makeHarness(level: 5) { $0.bestLevel = 5 }
        h.model.finishSplash()
        await h.model.startServices()
        #expect(h.ads.started == 1 && h.leaderboards.authenticated == 1)
        #expect(h.model.removeAdsPrice == "₺79,99")

        await h.model.buyRemoveAds()
        #expect(h.model.adsRemoved && h.model.purchaseState == .purchased)

        h.model.play()
        h.model.touchDown(at: h.clock.now)
        loseRun(h)
        #expect(!h.model.reviveNeedsAd)
        await h.model.revive()
        #expect(h.ads.rewardedShown == 0 && h.model.overlay == nil)

        h.clock.now += 10_000
        h.model.touchDown(at: h.clock.now)
        loseRun(h)
        h.model.leaveToMenu()
        #expect(!h.model.showingAd && h.ads.interstitialsShown == 0)
    }

    @Test func ownersSkipAdConsentAndLaterTransactionsAreFollowed() async {
        let h = makeHarness()
        h.purchases.adsRemoved = true
        h.model.finishSplash()
        await h.model.startServices()
        #expect(h.model.adsRemoved && h.ads.started == 0)
        h.purchases.deliver(owned: false)
        #expect(!h.model.adsRemoved)
    }

    @Test func restoreReportsWhetherAnythingWasFound() async {
        let h = makeHarness()
        await h.model.restorePurchases()
        #expect(h.model.purchaseState == .nothingToRestore && !h.model.adsRemoved)
        h.purchases.adsRemoved = true
        await h.model.restorePurchases()
        #expect(h.model.purchaseState == .restored && h.model.adsRemoved)
    }

    @Test func scoresGoToTheRightLeaderboards() {
        let h = startedGame(level: 2)
        _ = clearCurrentLevel(h)
        #expect(h.leaderboards.submitted.contains { $0.1 == .highScore && $0.0 == h.model.progress.highScore })
        #expect(h.leaderboards.submitted.contains { $0.1 == .bestLevel && $0.0 == h.model.progress.bestLevel })
        #expect(!h.leaderboards.submitted.contains { $0.1 == .daily })
        #expect(h.model.progress.stars(for: 2) == 3)
    }

    // MARK: - Level list, welcome, leaderboard

    @Test func levelListStartsOnlyReachedLevels() {
        let h = makeHarness(level: 6) { $0.bestLevel = 6 }
        h.model.finishSplash()
        h.model.openSheet(.levels)
        h.model.playLevel(7)
        #expect(h.model.screen == .menu && h.model.sheet == .levels)
        h.model.playLevel(3)
        #expect(h.model.screen == .game && h.model.sheet == nil)
        #expect(h.model.session.level == 3 && h.model.progress.level == 3 && h.model.progress.bestLevel == 6)
    }

    @Test func welcomeShowsOnceOnFirstLaunch() {
        let h = makeHarness { $0.welcomeSeen = false }
        h.model.finishSplash()
        #expect(h.model.sheet == .welcome)
        h.model.closeWelcome()
        #expect(h.model.sheet == nil)
        let again = GameModel(
            store: h.store, sound: MutedSound(), ads: FakeAds(), purchases: FakePurchases(),
            leaderboards: FakeLeaderboards(), clock: { 0 }
        )
        again.finishSplash()
        #expect(again.sheet == nil)
    }

    @Test func leaderboardAsksToSignInThenLoadsRows() async {
        let h = makeHarness()
        h.model.finishSplash()
        await h.model.startServices()
        h.model.openLeaderboard()
        #expect(h.model.leaderboardState == .signedOut)

        let rows = [LeaderboardRow(rank: 1, name: "Ada", score: 900, isLocalPlayer: true)]
        h.leaderboards.page = LeaderboardPage(rows: rows, localPlayer: rows[0])
        h.leaderboards.signIn(as: "Ada")
        #expect(h.model.playerName == "Ada")
        for _ in 0..<20 where h.model.leaderboardState == .loading { await Task.yield() }
        #expect(h.model.leaderboardState == .loaded(LeaderboardPage(rows: rows, localPlayer: rows[0])))

        h.leaderboards.page = nil
        h.model.selectLeaderboard(.daily)
        for _ in 0..<20 where h.model.leaderboardState == .loading { await Task.yield() }
        #expect(h.model.leaderboardBoard == .daily && h.model.leaderboardState == .unavailable)
    }

    // MARK: - Settings

    @Test func soundSettingSilencesAndPersists() {
        let h = startedGame()
        #expect(h.sound.played.contains(.start))
        h.model.toggleSound()
        #expect(!h.model.progress.soundOn && !h.store.load().soundOn)
        let before = h.sound.played.count
        h.clock.now = 1000.01
        h.model.touchDown(at: 1000.01)
        #expect(h.sound.played.count == before)
    }

    @Test func vibrationSettingPersists() {
        let h = makeHarness()
        h.model.toggleVibration()
        #expect(!h.model.progress.vibrationOn && !h.store.load().vibrationOn)
    }

    @Test func resetNeedsTwoTapsAndKeepsSettings() {
        let h = makeHarness(level: 9) { progress in
            progress.highScore = 5000
            progress.soundOn = false
        }
        h.model.finishSplash()
        h.model.openSheet(.settings)
        h.model.resetProgress()
        #expect(h.model.resetArmed && h.model.progress.level == 9)
        h.model.resetProgress()
        #expect(h.model.resetDone)
        #expect(h.model.progress.level == 1 && h.model.progress.highScore == 0)
        #expect(h.model.progress.soundOn == false)
        #expect(h.store.load().level == 1)
        #expect(h.model.hud.level == 1)
        h.model.closeSheet()
        #expect(!h.model.resetArmed && !h.model.resetDone)
    }
}
