import BallLockCore
import Foundation
import Observation

enum AppScreen: Equatable {
    case splash
    case menu
    case game
}

/// Campaign levels, or today's shared daily lock.
enum RunMode: Equatable {
    case campaign
    case daily(day: Int)
}

/// Cards that can open over the menu or over the pause card.
enum MenuSheet: Equatable {
    case settings
    case records
    /// Level list: every reached level with its best stars.
    case levels
    /// Game Center leaderboard drawn in the game's own style.
    case leaderboard
    /// First launch: Game Center nickname for the leaderboard.
    case welcome
}

/// What the leaderboard card shows.
enum LeaderboardState: Equatable {
    case loading
    case signedOut
    case loaded(LeaderboardPage)
    case unavailable
}

/// Numbers shown around the dial.
struct GameHUD: Equatable {
    var level = 1
    var ballsLeft = 0
    var score = 0
    var highScore = 0
    var lives = GameSession.startingLives
    var combo = 0
    var isDaily = false
}

struct LevelSummary: Equatable {
    let clearedLevel: Int
    let stars: Int
    let score: Int
    let bonus: Int
    let perfects: Int
    let balls: Int
    let bestCombo: Int
    var isDaily = false
    var isBoss = false
    /// Name of the vault theme the next level starts, when it is a new chapter.
    var newTheme: String?
    var nextIsBoss = false
    /// Daily streak after this clear.
    var dailyStreak = 0
}

struct RunSummary: Equatable {
    let score: Int
    let highScore: Int
    let level: Int
    let bestCombo: Int
    let isNewRecord: Bool
    var isDaily = false
}

enum GameOverlay: Equatable {
    case paused
    case cleared(LevelSummary)
    case over(RunSummary)
}

/// State of the "Reklamsız" purchase / restore buttons in settings.
enum PurchaseState: Equatable {
    case idle
    case busy
    case purchased
    case pending
    case failed
    case restored
    case nothingToRestore
}

/// A short-lived label drawn on the dial ("+120", "MÜKEMMEL!", "ERKEN!").
struct FloatingText: Equatable, Sendable {
    enum Style: Sendable { case points, perfect, combo, miss, unlocked }

    let text: String
    let style: Style
    /// Dial angle the label sits at; nil = centre line.
    let angle: Double?
    let born: Double
}

/// Owns the app flow (splash → menu → game) and the running level: forwards touches and
/// frames to `GameSession` / `DemoPlayer`, turns events into HUD numbers, labels, effects,
/// sounds, haptic triggers and overlays, and saves progress.
///
/// Per-frame state is `@ObservationIgnored`; the dial is redrawn by its `TimelineView` every
/// frame anyway, so only HUD, overlay and settings changes invalidate SwiftUI views.
@MainActor
@Observable
final class GameModel {
    static let textLifetime = 0.95
    static let clearedOverlayDelay = 1.15
    static let gameOverOverlayDelay = 0.65
    static let missTintDuration = 0.45
    static let hitFlashDuration = 0.18
    static let maxFrameStep = 0.05
    /// Lock: time for the gold glow to build on a clear, and to fade on a level start.
    static let lockOpenDuration = 0.7
    static let lockCloseDuration = 0.28
    static let feverCombo = 6

    private(set) var screen: AppScreen = .splash
    private(set) var sheet: MenuSheet?
    private(set) var overlay: GameOverlay?
    private(set) var hud = GameHUD()
    private(set) var progress: PlayerProgress
    private(set) var runMode: RunMode = .campaign
    /// Vault look of the level on screen (menu: the level BAŞLA continues from).
    private(set) var theme = VaultTheme.forChapter(0)
    /// Settings card: first tap on reset arms it, the second one resets.
    private(set) var resetArmed = false
    private(set) var resetDone = false
    /// Incremented on hit / miss / clear; drives `sensoryFeedback`.
    private(set) var hitCount = 0
    private(set) var missCount = 0
    private(set) var clearCount = 0

    /// Monetisation and Game Center (Aşama 5).
    private(set) var adsRemoved = false
    private(set) var removeAdsPrice: String?
    private(set) var purchaseState: PurchaseState = .idle
    private(set) var privacyOptionsRequired = false
    /// A full-screen ad is on screen or being opened; overlay buttons wait.
    private(set) var showingAd = false
    /// Game Center nickname, nil while signed out.
    private(set) var playerName: String?
    /// Set by debug screenshot scenes so Game Center (off in screenshot runs) does not clear the sample name.
    private var keepsSamplePlayerName = false
    /// Set by debug screenshot scenes so the consent and tracking prompts never cover a capture.
    @ObservationIgnored private var skipsAds = false
    private(set) var leaderboardBoard: Leaderboard = .highScore
    private(set) var leaderboardState: LeaderboardState = .loading
    /// Continues used in this run (`AdPolicy.maxRevivesPerRun`).
    private(set) var revivesUsed = 0
    /// The last rewarded ad could not be shown (none loaded, or closed early).
    private(set) var reviveUnavailable = false

    @ObservationIgnored private(set) var session = GameSession()
    @ObservationIgnored private(set) var demo: DemoPlayer
    @ObservationIgnored private(set) var effects = DialEffects()
    @ObservationIgnored private(set) var texts: [FloatingText] = []
    @ObservationIgnored private var levelStartedAt = 0.0
    @ObservationIgnored private var lastHitAt = -Double.infinity
    @ObservationIgnored private var lastMissAt = -Double.infinity
    @ObservationIgnored private var lastTick: Double?
    @ObservationIgnored private var pendingOverlay: GameOverlay?
    @ObservationIgnored private var pendingOverlayDue = 0.0
    @ObservationIgnored private var newRecordThisRun = false
    @ObservationIgnored private var reduceMotion = false
    @ObservationIgnored private var lockOpening = false
    @ObservationIgnored private var lockChangedAt = -Double.infinity
    @ObservationIgnored private var rng = SystemRandomNumberGenerator()
    @ObservationIgnored private var gameOversSinceAd = 0
    @ObservationIgnored private var lastAdAt: Double
    @ObservationIgnored private var servicesStarted = false

    private let store: ProgressStore
    private let sound: any SoundPlaying
    private let ads: any AdServing
    private let purchases: any PurchaseServing
    private let leaderboards: any LeaderboardServing
    private let clock: @MainActor () -> Double

    /// - Parameter clock: seconds on the same scale as `Date.timeIntervalSinceReferenceDate`,
    ///   which is what `TimelineView` frames and `DragGesture` touches report.
    init(
        store: ProgressStore,
        sound: any SoundPlaying,
        ads: any AdServing,
        purchases: any PurchaseServing,
        leaderboards: any LeaderboardServing,
        clock: @escaping @MainActor () -> Double
    ) {
        self.store = store
        self.sound = sound
        self.ads = ads
        self.purchases = purchases
        self.leaderboards = leaderboards
        self.clock = clock
        lastAdAt = clock()
        progress = store.load()
        var generator = SystemRandomNumberGenerator()
        demo = DemoPlayer(using: &generator)
        refreshHUD()
    }

    convenience init() {
        // Unit tests and debug screenshot scenes run without ads, purchases or Game Center.
        var offline = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        #if DEBUG
        if UserDefaults.standard.string(forKey: "scene") != nil { offline = true }
        #endif
        self.init(
            store: ProgressStore(defaults: .standard),
            sound: SoundEngine(),
            ads: offline ? NoAds() as any AdServing : GoogleAds(),
            purchases: offline ? NoPurchases() as any PurchaseServing : AppStorePurchases(),
            leaderboards: offline ? NoLeaderboards() as any LeaderboardServing : GameCenter(),
            clock: { Date().timeIntervalSinceReferenceDate }
        )
    }

    // MARK: - Store, ads, Game Center

    /// Once, when the menu first appears: Game Center sign-in, purchases, then ad consent.
    /// Players who own "Reklamsız" never see the consent form or the tracking prompt.
    func startServices() async {
        guard !servicesStarted else { return }
        servicesStarted = true
        if !keepsSamplePlayerName { playerName = leaderboards.playerName }
        leaderboards.authenticate { [weak self] name in
            guard let self, !keepsSamplePlayerName else { return }
            let changed = playerName != name
            playerName = name
            if changed, sheet == .leaderboard { loadLeaderboard() }
        }
        await purchases.start { [weak self] owned in self?.adsRemoved = owned }
        adsRemoved = purchases.adsRemoved
        removeAdsPrice = purchases.removeAdsPrice
        #if DEBUG
        // CI captures pass -noAds so the consent and tracking prompts never cover a screenshot.
        if ProcessInfo.processInfo.arguments.contains("-noAds") { skipsAds = true }
        #endif
        guard !adsRemoved, !skipsAds else { return }
        await ads.start()
        privacyOptionsRequired = ads.privacyOptionsRequired
    }

    func buyRemoveAds() async {
        guard purchaseState != .busy, !adsRemoved else { return }
        playSound(.click)
        purchaseState = .busy
        let outcome = await purchases.buyRemoveAds()
        adsRemoved = purchases.adsRemoved
        removeAdsPrice = purchases.removeAdsPrice ?? removeAdsPrice
        purchaseState = switch outcome {
        case .purchased: .purchased
        case .cancelled: .idle
        case .pending: .pending
        case .failed: .failed
        }
    }

    func restorePurchases() async {
        guard purchaseState != .busy else { return }
        playSound(.click)
        purchaseState = .busy
        let owned = await purchases.restore()
        adsRemoved = owned
        purchaseState = owned ? .restored : .nothingToRestore
    }

    func showPrivacyOptions() async {
        playSound(.click)
        await ads.presentPrivacyOptions()
        privacyOptionsRequired = ads.privacyOptionsRequired
    }

    /// Opens Game Center's own leaderboard screen (or its sign-in when signed out).
    func showLeaderboards() {
        playSound(.click)
        leaderboards.showLeaderboards()
    }

    func openLeaderboard() {
        openSheet(.leaderboard)
        loadLeaderboard()
    }

    func selectLeaderboard(_ board: Leaderboard) {
        guard board != leaderboardBoard else { return }
        playSound(.click)
        leaderboardBoard = board
        loadLeaderboard()
    }

    static let leaderboardRows = 25

    private func loadLeaderboard() {
        let board = leaderboardBoard
        guard playerName != nil else {
            leaderboardState = .signedOut
            return
        }
        leaderboardState = .loading
        Task { [weak self] in
            guard let self else { return }
            let page = await leaderboards.loadTop(board, count: Self.leaderboardRows)
            guard sheet == .leaderboard, leaderboardBoard == board else { return }
            leaderboardState = page.map { .loaded($0) } ?? .unavailable
        }
    }

    /// Welcome card: remembered so it shows once.
    func closeWelcome() {
        progress.welcomeSeen = true
        store.save(progress)
        closeSheet()
    }

    /// The game-over card may offer to continue this run.
    var canRevive: Bool {
        AdPolicy.canRevive(revivesUsed: revivesUsed, isDaily: runMode != .campaign)
    }

    var reviveNeedsAd: Bool {
        AdPolicy.reviveNeedsAd(adsRemoved: adsRemoved)
    }

    /// DEVAM ET on the game-over card: after a rewarded ad (or free with "Reklamsız") the same
    /// level goes on with the score kept and one life. The next tap starts play.
    func revive() async {
        guard case .over = overlay, canRevive, !showingAd else { return }
        playSound(.click)
        if reviveNeedsAd {
            showingAd = true
            let earned = await ads.showRewarded()
            showingAd = false
            guard earned else {
                reviveUnavailable = true
                return
            }
        }
        guard case .over = overlay, session.phase == .over else { return }
        revivesUsed += 1
        reviveUnavailable = false
        session.revive()
        overlay = nil
        pendingOverlay = nil
        texts.removeAll()
        effects.clear()
        lastMissAt = -.infinity
        texts.append(FloatingText(text: String(localized: "DEVAM!"), style: .unlocked, angle: nil, born: clock()))
        playSound(.lockClose)
        refreshHUD()
    }

    /// ANA MENÜ on any overlay; from a game-over card it may first show an interstitial.
    func leaveToMenu() {
        playSound(.click)
        if case .over = overlay {
            leaveGameOver { [weak self] in self?.goToMenu() }
        } else {
            goToMenu()
        }
    }

    /// Leaving a game-over card is the only moment an interstitial may appear (`AdPolicy`).
    private func leaveGameOver(then next: @escaping @MainActor () -> Void) {
        let due = AdPolicy.shouldShowInterstitial(
            gameOversSinceLastAd: gameOversSinceAd,
            secondsSinceLastAd: clock() - lastAdAt,
            bestLevel: progress.bestLevel,
            adsRemoved: adsRemoved
        )
        guard due, !showingAd else {
            next()
            return
        }
        gameOversSinceAd = 0
        showingAd = true
        Task { [weak self] in
            guard let self else { return }
            await ads.showInterstitial()
            showingAd = false
            lastAdAt = clock()
            next()
        }
    }

    func setReduceMotion(_ enabled: Bool) {
        reduceMotion = enabled
    }

    // MARK: - Screens

    func finishSplash() {
        guard screen == .splash else { return }
        if progress.soundOn { sound.prepare() }
        goToMenu()
        if !progress.welcomeSeen { sheet = .welcome }
        Task { await startServices() }
    }

    func goToMenu() {
        screen = .menu
        runMode = .campaign
        overlay = nil
        sheet = nil
        pendingOverlay = nil
        texts.removeAll()
        effects.clear()
        demo.reset(using: &rng)
        closeLock(at: clock())
        refreshHUD()
    }

    /// BAŞLA: continue from the saved level with a fresh score.
    func play() {
        sheet = nil
        runMode = .campaign
        playSound(.start)
        start(level: progress.level, mode: .new)
    }

    /// A level picked from the level list (only levels already reached).
    func playLevel(_ level: Int) {
        guard progress.isUnlocked(level) else { return }
        progress.level = level
        store.save(progress)
        sheet = nil
        runMode = .campaign
        playSound(.start)
        start(level: level, mode: .new)
    }

    func playFromLevelOne() {
        progress.level = 1
        store.save(progress)
        sheet = nil
        runMode = .campaign
        playSound(.start)
        start(level: 1, mode: .new)
    }

    /// Today's shared lock. Replays are allowed; the best result of the day is kept.
    func playDaily() {
        sheet = nil
        runMode = .daily(day: today())
        playSound(.start)
        start(level: 0, mode: .new)
    }

    /// Day number of the player's local calendar date, for the daily lock.
    func today() -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let parts = calendar.dateComponents([.year, .month, .day], from: Date(timeIntervalSinceReferenceDate: clock()))
        return DailyLock.dayNumber(year: parts.year ?? 2000, month: parts.month ?? 1, day: parts.day ?? 1)
    }

    /// Starts a campaign level, or (daily mode, `level` ignored) today's lock from scratch.
    func start(level: Int, mode: StartMode) {
        screen = .game
        switch runMode {
        case .campaign:
            session.start(level: level, mode: mode, using: &rng)
        case let .daily(day):
            session.start(level: DailyLock.level(forDay: day), mode: .new, layout: DailyLock.layout(forDay: day))
        }
        if mode == .new {
            newRecordThisRun = false
            revivesUsed = 0
        }
        reviveUnavailable = false
        overlay = nil
        pendingOverlay = nil
        texts.removeAll()
        effects.clear()
        levelStartedAt = clock()
        lastHitAt = -.infinity
        lastMissAt = -.infinity
        closeLock(at: levelStartedAt)
        playSound(.lockClose)
        refreshHUD()
    }

    /// The lock closes again (gold glow fades).
    private func closeLock(at time: Double) {
        lockOpening = false
        lockChangedAt = time
    }

    private func openLock(at time: Double) {
        lockOpening = true
        lockChangedAt = time
        let tip = DialRenderer.unlockSparkPoint
        effects.scheduleBurst(x: tip.x, y: tip.y, at: time + 0.12)
    }

    /// 0 closed … 1 open.
    func lockOpen(at now: Double) -> Double {
        let t = now - lockChangedAt
        return lockOpening ? min(1, max(0, t / Self.lockOpenDuration)) : max(0, 1 - max(0, t) / Self.lockCloseDuration)
    }

    // MARK: - Overlays

    func pause() {
        guard screen == .game, overlay == nil, pendingOverlay == nil else { return }
        guard session.phase == .ready || session.phase == .playing else { return }
        overlay = .paused
    }

    /// The main button of the current overlay.
    func continueFromOverlay() {
        switch overlay {
        case .paused:
            playSound(.click)
            overlay = nil
            session.resume(at: clock())
        case let .cleared(summary) where summary.isDaily:
            playSound(.click)
            start(level: 0, mode: .new)
        case let .cleared(summary):
            playSound(.click)
            start(level: summary.clearedLevel + 1, mode: .next)
        case .over:
            playSound(.click)
            leaveGameOver { [weak self] in
                guard let self else { return }
                start(level: session.level, mode: .new)
            }
        case nil:
            break
        }
    }

    func restartLevel() {
        playSound(.click)
        start(level: session.level, mode: runMode == .campaign ? .restart : .new)
    }

    func openSheet(_ next: MenuSheet) {
        playSound(.click)
        resetArmed = false
        resetDone = false
        sheet = next
    }

    func closeSheet() {
        playSound(.click)
        sheet = nil
        resetArmed = false
        resetDone = false
        refreshHUD()
    }

    // MARK: - Settings

    func toggleSound() {
        progress.soundOn.toggle()
        store.save(progress)
        if progress.soundOn {
            sound.prepare()
            sound.play(.click)
        }
    }

    func toggleVibration() {
        progress.vibrationOn.toggle()
        store.save(progress)
        playSound(.click)
    }

    func resetProgress() {
        playSound(.click)
        guard resetArmed else {
            resetArmed = true
            resetDone = false
            return
        }
        progress.resetProgress()
        store.save(progress)
        resetArmed = false
        resetDone = true
        refreshHUD()
    }

    func buttonClick() {
        playSound(.click)
    }

    // MARK: - Input and time

    func touchDown(at time: Double) {
        guard screen == .game, overlay == nil, sheet == nil else { return }
        let t = min(time, clock())
        apply(session.tap(at: t), at: t)
    }

    func tick(to time: Double) {
        let dt = lastTick.map { min(max(time - $0, 0), Self.maxFrameStep) } ?? 0
        lastTick = time

        switch screen {
        case .splash:
            return
        case .menu:
            let wasEmpty = !demo.balls.contains(where: \.isAlive)
            if let popped = demo.update(dt: dt, using: &rng) {
                let p = DialMath.dialPoint(demo.balls[popped].angle)
                effects.burst(x: p.x, y: p.y, count: 34, power: 0.9, using: &rng)
                effects.ring(x: p.x, y: p.y, tint: .hit)
                effects.glow(x: p.x, y: p.y, scale: 0.9)
                lastHitAt = time
                if !demo.balls.contains(where: \.isAlive) { openLock(at: time) }
            } else if wasEmpty, demo.balls.contains(where: \.isAlive) {
                closeLock(at: time)
            }
        case .game:
            guard overlay != .paused else { return }
            let events = session.advance(to: time)
            if !events.isEmpty { apply(events, at: time) }
            if let pending = pendingOverlay, time >= pendingOverlayDue {
                overlay = pending
                pendingOverlay = nil
                if case .over = pending { playSound(.gameOver) }
            }
            #if DEBUG
            autoplayStep(at: time)
            #endif
        }
        effects.update(dt: dt, now: time, using: &rng)
        texts.removeAll { time - $0.born > Self.textLifetime }
    }

    // MARK: - Drawing snapshot

    /// What the dial should show at `now`. In a game the needle is extrapolated from the last
    /// simulated moment so the picture is never a frame behind the clock that judges touches.
    func frame(at now: Double) -> DialFrame {
        let tint: DialFrame.NeedleTint =
            if now - lastMissAt < Self.missTintDuration { .miss }
            else if now - lastHitAt < Self.hitFlashDuration { .flash }
            else { .normal }

        let labels = texts.compactMap { text -> DialFrame.TextSprite? in
            let age = (now - text.born) / Self.textLifetime
            guard age >= 0, age < 1 else { return nil }
            return .init(text: text.text, style: text.style, angle: text.angle, age: age)
        }

        if screen != .game {
            let balls = demo.balls.enumerated().compactMap { index, ball -> DialFrame.BallSprite? in
                guard ball.isAlive else { return nil }
                return .init(angle: ball.angle, growth: demo.spawnProgress(ofBall: index), highlighted: false)
            }
            return DialFrame(
                balls: balls,
                needleAngle: demo.needleAngle,
                direction: demo.direction,
                speed: DemoPlayer.speed,
                showTrail: true,
                needleTint: tint,
                readyLevel: nil,
                texts: labels,
                effects: effects,
                time: now,
                theme: theme,
                lockOpen: lockOpen(at: now),
                tapHint: true,
                tapHintAnimated: !reduceMotion
            )
        }

        let moving = session.phase == .playing && overlay == nil
        let ahead = moving ? min(max(now - session.simTime, 0), GameSession.maxStep) : 0
        let direction = Double(session.direction)
        // Ring frame (for the hit window) and screen angles, extrapolated to `now`.
        let ringNeedle = session.needleAngle + (direction * session.currentSpeed - session.ringSpin) * ahead
        let needle = DialMath.wrap(session.worldNeedleAngle + direction * session.currentSpeed * ahead)
        let spin = session.ringSpin * ahead
        let window = session.config.hitWindow

        var balls: [DialFrame.BallSprite] = []
        for (index, ball) in session.balls.enumerated() where ball.isAlive {
            let growth = (now - levelStartedAt - Double(index) * DemoPlayer.spawnStagger) / DemoPlayer.spawnDuration
            let distance = DialMath.wrap(ball.angle - ringNeedle)
            balls.append(.init(
                angle: DialMath.wrap(session.worldAngle(of: ball) + spin),
                kind: ball.kind,
                cracked: ball.isCracked,
                growth: min(1, max(0, growth)),
                highlighted: moving && !ball.isGuarded && abs(distance) <= window
            ))
        }

        let combo = session.combo
        return DialFrame(
            balls: balls,
            needleAngle: needle,
            direction: session.direction,
            speed: session.currentSpeed,
            showTrail: moving,
            needleTint: tint,
            readyLevel: session.phase == .ready ? session.level : nil,
            readyIntro: session.phase == .ready ? readyIntro() : nil,
            texts: labels,
            effects: effects,
            time: now,
            theme: theme,
            lockOpen: lockOpen(at: now),
            frost: reduceMotion ? min(0.5, session.slowRemaining(at: now)) : session.slowRemaining(at: now),
            fever: combo >= Self.feverCombo ? min(1, Double(combo - Self.feverCombo + 1) / 5) : 0
        )
    }

    private func readyIntro() -> DialFrame.ReadyIntro? {
        if case .daily = runMode { return .daily }
        if session.isBoss { return .boss(pattern: Self.patternName(BossLock.pattern(for: session.level))) }
        if let kind = BallKind.introduced(at: session.level) {
            return .newBall(kind, name: Self.ballName(kind), hint: Self.ballHint(kind))
        }
        return nil
    }

    static func patternName(_ pattern: BossLock.Pattern) -> String {
        switch pattern {
        case .wheel: String(localized: "ÇARK")
        case .crown: String(localized: "ALTIN TAÇ")
        case .twins: String(localized: "İKİZLER")
        case .minefield: String(localized: "MAYIN TARLASI")
        }
    }

    static func ballName(_ kind: BallKind) -> String {
        switch kind {
        case .normal: String(localized: "TOP")
        case .gold: String(localized: "ALTIN TOP")
        case .ice: String(localized: "BUZ TOP")
        case .double: String(localized: "ÇİFT TOP")
        case .bomb: String(localized: "BOMBA")
        }
    }

    static func ballHint(_ kind: BallKind) -> String {
        switch kind {
        case .normal: ""
        case .gold: String(localized: "Çift puan kazandırır")
        case .ice: String(localized: "İbreyi bir süre yavaşlatır")
        case .double: String(localized: "İki kez vurman gerekir")
        case .bomb: String(localized: "Sakın dokunma, geçmesine izin ver!")
        }
    }

    // MARK: - Events

    private func apply(_ events: [GameEvent], at time: Double) {
        for event in events {
            switch event {
            case .started:
                playSound(.start)

            case let .hit(ball, points, perfect, combo):
                let target = session.balls[ball]
                let popped = !target.isAlive
                if popped { progress.registerPop() }
                hitCount += 1
                lastHitAt = time
                let angle = session.worldAngle(of: target)
                let p = DialMath.dialPoint(angle)
                let big = perfect || target.kind == .gold
                effects.burst(x: p.x, y: p.y, count: popped ? (big ? 70 : 45) : 22, power: big ? 1.25 : 1, using: &rng)
                effects.ring(x: p.x, y: p.y, tint: target.kind == .ice ? .burst : (big ? .perfect : .hit))
                effects.glow(x: p.x, y: p.y, scale: big ? 1.4 : 1)
                texts.append(FloatingText(text: "+\(points)", style: .points, angle: angle, born: time))
                switch target.kind {
                case .gold:
                    texts.append(FloatingText(text: String(localized: "ALTIN x2!"), style: .perfect, angle: nil, born: time))
                    playSound(.gold)
                case .ice:
                    texts.append(FloatingText(text: String(localized: "YAVAŞLADI!"), style: .combo, angle: nil, born: time))
                    playSound(.ice)
                case .double where !popped:
                    texts.append(FloatingText(text: String(localized: "ÇATLADI!"), style: .combo, angle: nil, born: time))
                    playSound(.crack)
                default:
                    if perfect {
                        texts.append(FloatingText(text: String(localized: "MÜKEMMEL!"), style: .perfect, angle: nil, born: time))
                    } else if combo >= 3 {
                        texts.append(FloatingText(text: String(localized: "KOMBO x\(combo)"), style: .combo, angle: nil, born: time))
                    }
                }
                playSound(.hit(combo: combo))
                if perfect { playSound(.perfect) }

            case let .miss(kind, ball):
                missCount += 1
                lastMissAt = time
                effects.shake = reduceMotion ? 0 : 1
                effects.redFlash = reduceMotion ? 0.5 : 1
                let label = switch kind {
                case .early: String(localized: "ERKEN!")
                case .late: String(localized: "GEÇ!")
                case .passed: String(localized: "KAÇTI!")
                case .bomb: String(localized: "BOMBA!")
                }
                let angle = ball.map { session.worldAngle(of: session.balls[$0]) } ?? session.worldNeedleAngle
                if kind == .bomb {
                    let p = DialMath.dialPoint(angle)
                    effects.burst(x: p.x, y: p.y, count: 90, power: 1.5, using: &rng)
                    effects.ring(x: p.x, y: p.y, tint: .hit, to: DialEffects.ball * 7)
                    effects.glow(x: p.x, y: p.y, scale: 1.8)
                    playSound(.bomb)
                } else if ball != nil {
                    effects.markMiss(angle: angle)
                }
                texts.append(FloatingText(text: label, style: .miss, angle: angle, born: time))
                playSound(.miss)

            case let .levelCleared(bonus, stars):
                clearCount += 1
                let level = session.level
                var summary = LevelSummary(
                    clearedLevel: level,
                    stars: stars,
                    score: session.score,
                    bonus: bonus,
                    perfects: session.perfects,
                    balls: session.balls.filter(\.kind.isTarget).count,
                    bestCombo: session.maxCombo,
                    isBoss: session.isBoss
                )
                switch runMode {
                case .campaign:
                    progress.levelCleared(level, stars: stars)
                    if progress.record(score: session.score, maxCombo: session.maxCombo) { newRecordThisRun = true }
                    leaderboards.submit(progress.highScore, to: .highScore)
                    leaderboards.submit(progress.bestLevel, to: .bestLevel)
                    let next = LevelConfig(level: level + 1)
                    if next.chapter != LevelConfig(level: level).chapter {
                        summary.newTheme = VaultTheme.forChapter(next.chapter).name
                    }
                    summary.nextIsBoss = BossLock.isBoss(level: level + 1)
                case let .daily(day):
                    progress.recordDaily(day: day, score: session.score, stars: stars)
                    progress.record(score: 0, maxCombo: session.maxCombo)
                    leaderboards.submit(session.score, to: .daily)
                    summary.isDaily = true
                    summary.dailyStreak = progress.dailyStreak(on: day)
                }
                store.save(progress)
                effects.ringFlash = reduceMotion ? 0.5 : 1
                for (index, ball) in session.balls.enumerated() {
                    let p = DialMath.dialPoint(session.worldAngle(of: ball))
                    if ball.kind == .bomb {
                        effects.burst(x: p.x, y: p.y, count: 14, power: 0.5, using: &rng)
                    } else {
                        effects.scheduleBurst(x: p.x, y: p.y, at: time + 0.08 + Double(index) * 0.06)
                    }
                }
                effects.ring(x: 0, y: 0, tint: .unlock, from: 0.2, to: 1.4, life: 0.9)
                openLock(at: time)
                // The unlock title replaces any centre label ("MÜKEMMEL!", "KOMBO") from the last hit.
                texts.removeAll { $0.angle == nil }
                texts.append(FloatingText(text: String(localized: "KİLİT AÇILDI!"), style: .unlocked, angle: nil, born: time))
                playSound(.unlock)
                playSound(.levelCleared)
                schedule(.cleared(summary), at: time + Self.clearedOverlayDelay)

            case .gameOver:
                var isDaily = false
                gameOversSinceAd += 1
                reviveUnavailable = false
                switch runMode {
                case .campaign:
                    if progress.record(score: session.score, maxCombo: session.maxCombo) { newRecordThisRun = true }
                    leaderboards.submit(progress.highScore, to: .highScore)
                case let .daily(day):
                    progress.recordDaily(day: day, score: session.score, stars: 0)
                    progress.record(score: 0, maxCombo: session.maxCombo)
                    isDaily = true
                }
                store.save(progress)
                schedule(.over(RunSummary(
                    score: session.score,
                    highScore: isDaily ? progress.dailyBestScore : progress.highScore,
                    level: session.level,
                    bestCombo: session.maxCombo,
                    isNewRecord: !isDaily && newRecordThisRun,
                    isDaily: isDaily
                )), at: time + Self.gameOverOverlayDelay)
            }
        }
        refreshHUD()
    }

    #if DEBUG
    @ObservationIgnored private var autoplay = false

    /// Screenshot / demo states chosen with the `-scene <name>` launch argument. Debug builds only;
    /// the sample records are kept in memory for display.
    func applyDebugScene(_ name: String) {
        skipsAds = true
        progress.highScore = 12_460
        progress.level = 8
        progress.bestLevel = 8
        progress.totalPops = 342
        progress.bestCombo = 11
        progress.welcomeSeen = true
        progress.levelStars = [1: 3, 2: 3, 3: 2, 4: 3, 5: 1, 6: 2, 7: 3]
        finishSplash()

        switch name {
        case "autoplay":
            autoplay = true
            start(level: 5, mode: .new)
            touchDown(at: clock())
        case "paused":
            start(level: 4, mode: .new)
            touchDown(at: clock())
            pause()
        case "cleared":
            start(level: 3, mode: .new)
            overlay = .cleared(LevelSummary(clearedLevel: 3, stars: 2, score: 2_840, bonus: 1_050, perfects: 4, balls: 6, bestCombo: 6))
        case "over":
            start(level: 7, mode: .new)
            overlay = .over(RunSummary(score: 13_120, highScore: 13_120, level: 7, bestCombo: 9, isNewRecord: true))
        case "unlock":
            autoplay = true
            start(level: 1, mode: .new)
            touchDown(at: clock())
        case "specials":
            autoplay = true
            start(level: 9, mode: .new)
            touchDown(at: clock())
        case "theme":
            autoplay = true
            start(level: 23, mode: .new)
            touchDown(at: clock())
        case "boss":
            autoplay = true
            start(level: 15, mode: .new)
            touchDown(at: clock())
        case "bossready":
            start(level: 10, mode: .new)
        case "newball":
            start(level: 8, mode: .new)
        case "daily":
            progress.recordDaily(day: today() - 2, score: 2_900, stars: 2)
            progress.recordDaily(day: today() - 1, score: 3_200, stars: 3)
        case "dailyplay":
            autoplay = true
            playDaily()
            touchDown(at: clock())
        case "settings":
            openSheet(.settings)
        case "records":
            openSheet(.records)
        case "levels":
            progress.bestLevel = 14
            progress.levelStars.merge([8: 3, 9: 2, 10: 3, 11: 1, 12: 2, 13: 3]) { _, new in new }
            openSheet(.levels)
        case "welcome":
            playerName = "KilitUstası"
            keepsSamplePlayerName = true
            openSheet(.welcome)
        case "leaderboard":
            playerName = "KilitUstası"
            keepsSamplePlayerName = true
            let names = ["NeonAvcı", "ŞimşekParmak", "Kasa_Kıran", "TopKralı", "İbreUstası", "GeceKuşu", "AltınAnahtar", "KilitUstası", "Hızlı_Ali", "Mavişİbre"]
            let rows = names.enumerated().map { index, name in
                LeaderboardRow(rank: index + 1, name: name, score: 48_200 - index * 3_150 - index * index * 90, isLocalPlayer: name == "KilitUstası")
            }
            openSheet(.leaderboard)
            leaderboardState = .loaded(LeaderboardPage(rows: rows, localPlayer: rows[7]))
        default:
            break
        }
        refreshHUD()
    }

    /// Plays perfectly by itself: taps as each ball reaches the needle and moves on after a clear.
    private func autoplayStep(at time: Double) {
        guard autoplay else { return }
        if case .cleared = overlay {
            continueFromOverlay()
            touchDown(at: time)
            return
        }
        guard session.phase == .playing, overlay == nil else { return }
        let config = session.config
        for ball in session.balls where ball.isAlive && !ball.isGuarded && ball.kind.isTarget {
            let d = session.signedDistance(to: ball)
            if d <= config.perfectWindow * 0.5, d >= -config.hitWindow * 0.9 {
                apply(session.tap(at: time), at: time)
                return
            }
        }
    }
    #endif

    private func schedule(_ next: GameOverlay, at due: Double) {
        pendingOverlay = next
        pendingOverlayDue = due
    }

    private func playSound(_ effect: SoundEffect) {
        guard progress.soundOn else { return }
        sound.play(effect)
    }

    private func refreshHUD() {
        let next: GameHUD
        if screen == .game {
            var best = max(progress.highScore, session.score)
            var isDaily = false
            if case let .daily(day) = runMode {
                isDaily = true
                best = max(progress.dailyResult(on: day)?.score ?? 0, session.score)
            }
            next = GameHUD(
                level: session.level,
                ballsLeft: session.aliveCount,
                score: session.score,
                highScore: best,
                lives: session.lives,
                combo: session.combo,
                isDaily: isDaily
            )
        } else {
            next = GameHUD(
                level: progress.level,
                ballsLeft: LevelConfig(level: progress.level).ballCount,
                score: 0,
                highScore: progress.highScore,
                lives: GameSession.startingLives,
                combo: 0
            )
        }
        if next != hud { hud = next }

        let nextTheme: VaultTheme = switch (screen, runMode) {
        case (.game, .daily(let day)): VaultTheme.forChapter(day)
        case (.game, .campaign): VaultTheme.forChapter(session.config.chapter)
        default: VaultTheme.forChapter(LevelConfig(level: progress.level).chapter)
        }
        if nextTheme != theme { theme = nextTheme }
    }
}
