import BallLockCore
import Foundation
import Observation

enum AppScreen: Equatable {
    case splash
    case menu
    case game
}

/// Cards that can open over the menu or over the pause card.
enum MenuSheet: Equatable {
    case settings
    case records
}

/// Numbers shown around the dial.
struct GameHUD: Equatable {
    var level = 1
    var ballsLeft = 0
    var score = 0
    var highScore = 0
    var lives = GameSession.startingLives
    var combo = 0
}

struct LevelSummary: Equatable {
    let clearedLevel: Int
    let stars: Int
    let score: Int
    let bonus: Int
    let perfects: Int
    let balls: Int
    let bestCombo: Int
}

struct RunSummary: Equatable {
    let score: Int
    let highScore: Int
    let level: Int
    let bestCombo: Int
    let isNewRecord: Bool
}

enum GameOverlay: Equatable {
    case paused
    case cleared(LevelSummary)
    case over(RunSummary)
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

    private(set) var screen: AppScreen = .splash
    private(set) var sheet: MenuSheet?
    private(set) var overlay: GameOverlay?
    private(set) var hud = GameHUD()
    private(set) var progress: PlayerProgress
    /// Settings card: first tap on reset arms it, the second one resets.
    private(set) var resetArmed = false
    private(set) var resetDone = false
    /// Incremented on hit / miss / clear; drives `sensoryFeedback`.
    private(set) var hitCount = 0
    private(set) var missCount = 0
    private(set) var clearCount = 0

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
    @ObservationIgnored private var rng = SystemRandomNumberGenerator()

    private let store: ProgressStore
    private let sound: any SoundPlaying
    private let clock: @MainActor () -> Double

    /// - Parameter clock: seconds on the same scale as `Date.timeIntervalSinceReferenceDate`,
    ///   which is what `TimelineView` frames and `DragGesture` touches report.
    init(store: ProgressStore, sound: any SoundPlaying, clock: @escaping @MainActor () -> Double) {
        self.store = store
        self.sound = sound
        self.clock = clock
        progress = store.load()
        var generator = SystemRandomNumberGenerator()
        demo = DemoPlayer(using: &generator)
        refreshHUD()
    }

    convenience init() {
        self.init(
            store: ProgressStore(defaults: .standard),
            sound: SoundEngine(),
            clock: { Date().timeIntervalSinceReferenceDate }
        )
    }

    func setReduceMotion(_ enabled: Bool) {
        reduceMotion = enabled
    }

    // MARK: - Screens

    func finishSplash() {
        guard screen == .splash else { return }
        if progress.soundOn { sound.prepare() }
        goToMenu()
    }

    func goToMenu() {
        screen = .menu
        overlay = nil
        sheet = nil
        pendingOverlay = nil
        texts.removeAll()
        effects.clear()
        demo.reset(using: &rng)
        refreshHUD()
    }

    /// BAŞLA: continue from the saved level with a fresh score.
    func play() {
        sheet = nil
        playSound(.start)
        start(level: progress.level, mode: .new)
    }

    func playFromLevelOne() {
        progress.level = 1
        store.save(progress)
        sheet = nil
        playSound(.start)
        start(level: 1, mode: .new)
    }

    func start(level: Int, mode: StartMode) {
        screen = .game
        session.start(level: level, mode: mode, using: &rng)
        if mode == .new { newRecordThisRun = false }
        overlay = nil
        pendingOverlay = nil
        texts.removeAll()
        effects.clear()
        levelStartedAt = clock()
        lastHitAt = -.infinity
        lastMissAt = -.infinity
        refreshHUD()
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
        case let .cleared(summary):
            playSound(.click)
            start(level: summary.clearedLevel + 1, mode: .next)
        case .over:
            playSound(.click)
            start(level: session.level, mode: .new)
        case nil:
            break
        }
    }

    func restartLevel() {
        playSound(.click)
        start(level: session.level, mode: .restart)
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
            if let popped = demo.update(dt: dt, using: &rng) {
                let p = DialMath.dialPoint(demo.balls[popped].angle)
                effects.burst(x: p.x, y: p.y, count: 34, power: 0.9, using: &rng)
                effects.ring(x: p.x, y: p.y, tint: .hit)
                effects.glow(x: p.x, y: p.y, scale: 0.9)
                lastHitAt = time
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
                time: now
            )
        }

        let moving = session.phase == .playing && overlay == nil
        let ahead = moving ? min(max(now - session.simTime, 0), GameSession.maxStep) : 0
        let needle = DialMath.wrap(session.needleAngle + Double(session.direction) * session.speed * ahead)
        let window = session.config.hitWindow

        var balls: [DialFrame.BallSprite] = []
        for (index, ball) in session.balls.enumerated() where ball.isAlive {
            let growth = (now - levelStartedAt - Double(index) * DemoPlayer.spawnStagger) / DemoPlayer.spawnDuration
            let distance = DialMath.wrap(ball.angle - needle)
            balls.append(.init(
                angle: ball.angle,
                growth: min(1, max(0, growth)),
                highlighted: moving && abs(distance) <= window
            ))
        }

        return DialFrame(
            balls: balls,
            needleAngle: needle,
            direction: session.direction,
            speed: session.speed,
            showTrail: moving,
            needleTint: tint,
            readyLevel: session.phase == .ready ? session.level : nil,
            texts: labels,
            effects: effects,
            time: now
        )
    }

    // MARK: - Events

    private func apply(_ events: [GameEvent], at time: Double) {
        for event in events {
            switch event {
            case .started:
                playSound(.start)

            case let .hit(ball, points, perfect, combo):
                progress.registerPop()
                hitCount += 1
                lastHitAt = time
                let angle = session.balls[ball].angle
                let p = DialMath.dialPoint(angle)
                effects.burst(x: p.x, y: p.y, count: perfect ? 70 : 45, power: perfect ? 1.25 : 1, using: &rng)
                effects.ring(x: p.x, y: p.y, tint: perfect ? .perfect : .hit)
                effects.glow(x: p.x, y: p.y, scale: perfect ? 1.4 : 1)
                texts.append(FloatingText(text: "+\(points)", style: .points, angle: angle, born: time))
                if perfect {
                    texts.append(FloatingText(text: String(localized: "MÜKEMMEL!"), style: .perfect, angle: nil, born: time))
                } else if combo >= 3 {
                    texts.append(FloatingText(text: String(localized: "KOMBO x\(combo)"), style: .combo, angle: nil, born: time))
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
                }
                let angle = ball.map { session.balls[$0].angle } ?? session.needleAngle
                if ball != nil { effects.markMiss(angle: angle) }
                texts.append(FloatingText(text: label, style: .miss, angle: angle, born: time))
                playSound(.miss)

            case let .levelCleared(bonus, stars):
                clearCount += 1
                progress.levelCleared(session.level)
                if progress.record(score: session.score, maxCombo: session.maxCombo) { newRecordThisRun = true }
                store.save(progress)
                effects.ringFlash = reduceMotion ? 0.5 : 1
                for (index, ball) in session.balls.enumerated() {
                    let p = DialMath.dialPoint(ball.angle)
                    effects.scheduleBurst(x: p.x, y: p.y, at: time + 0.08 + Double(index) * 0.06)
                }
                effects.ring(x: 0, y: 0, tint: .unlock, from: 0.2, to: 1.4, life: 0.9)
                texts.append(FloatingText(text: String(localized: "KİLİT AÇILDI!"), style: .unlocked, angle: nil, born: time))
                playSound(.levelCleared)
                schedule(.cleared(LevelSummary(
                    clearedLevel: session.level,
                    stars: stars,
                    score: session.score,
                    bonus: bonus,
                    perfects: session.perfects,
                    balls: session.balls.count,
                    bestCombo: session.maxCombo
                )), at: time + Self.clearedOverlayDelay)

            case .gameOver:
                if progress.record(score: session.score, maxCombo: session.maxCombo) { newRecordThisRun = true }
                store.save(progress)
                schedule(.over(RunSummary(
                    score: session.score,
                    highScore: progress.highScore,
                    level: session.level,
                    bestCombo: session.maxCombo,
                    isNewRecord: newRecordThisRun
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
        progress.highScore = 12_460
        progress.level = 8
        progress.bestLevel = 8
        progress.totalPops = 342
        progress.bestCombo = 11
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
        case "settings":
            openSheet(.settings)
        case "records":
            openSheet(.records)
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
        for ball in session.balls where ball.isAlive {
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
            next = GameHUD(
                level: session.level,
                ballsLeft: session.aliveCount,
                score: session.score,
                highScore: max(progress.highScore, session.score),
                lives: session.lives,
                combo: session.combo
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
    }
}
