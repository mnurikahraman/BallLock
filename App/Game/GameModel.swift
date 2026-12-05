import BallLockCore
import Foundation
import Observation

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

/// Owns the running game: forwards touches and frames to `GameSession`, turns its events into
/// HUD numbers, labels, haptic triggers and overlays, and saves progress.
///
/// Per-frame simulation state is `@ObservationIgnored`; the dial is redrawn by its `TimelineView`
/// every frame anyway, so only HUD/overlay changes invalidate SwiftUI views.
@MainActor
@Observable
final class GameModel {
    static let textLifetime = 0.95
    static let clearedOverlayDelay = 1.15
    static let gameOverOverlayDelay = 0.65
    static let missTintDuration = 0.45
    static let hitFlashDuration = 0.18

    private(set) var hud = GameHUD()
    private(set) var overlay: GameOverlay?
    /// Incremented on every hit / miss; drives `sensoryFeedback`.
    private(set) var hitCount = 0
    private(set) var missCount = 0

    @ObservationIgnored private(set) var session = GameSession()
    @ObservationIgnored private(set) var texts: [FloatingText] = []
    @ObservationIgnored private var levelStartedAt = 0.0
    @ObservationIgnored private var lastHitAt = -Double.infinity
    @ObservationIgnored private var lastMissAt = -Double.infinity
    @ObservationIgnored private var pendingOverlay: GameOverlay?
    @ObservationIgnored private var pendingOverlayDue = 0.0
    @ObservationIgnored private var newRecordThisRun = false
    @ObservationIgnored private var progress: PlayerProgress
    @ObservationIgnored private var rng = SystemRandomNumberGenerator()

    private let store: ProgressStore
    private let clock: @MainActor () -> Double

    /// - Parameter clock: seconds on the same scale as `Date.timeIntervalSinceReferenceDate`,
    ///   which is what `TimelineView` frames and `DragGesture` touches report.
    init(store: ProgressStore, clock: @escaping @MainActor () -> Double) {
        self.store = store
        self.clock = clock
        progress = store.load()
        start(level: progress.level, mode: .new)
    }

    convenience init() {
        self.init(
            store: ProgressStore(defaults: .standard),
            clock: { Date().timeIntervalSinceReferenceDate }
        )
    }

    // MARK: - Flow

    func start(level: Int, mode: StartMode) {
        session.start(level: level, mode: mode, using: &rng)
        if mode == .new { newRecordThisRun = false }
        overlay = nil
        pendingOverlay = nil
        texts.removeAll()
        levelStartedAt = clock()
        lastHitAt = -.infinity
        lastMissAt = -.infinity
        refreshHUD()
    }

    func pause() {
        guard overlay == nil, pendingOverlay == nil else { return }
        guard session.phase == .ready || session.phase == .playing else { return }
        overlay = .paused
    }

    /// The main button of the current overlay.
    func continueFromOverlay() {
        switch overlay {
        case .paused:
            overlay = nil
            session.resume(at: clock())
        case let .cleared(summary):
            start(level: summary.clearedLevel + 1, mode: .next)
        case .over:
            start(level: session.level, mode: .new)
        case nil:
            break
        }
    }

    func restartLevel() {
        start(level: session.level, mode: .restart)
    }

    // MARK: - Input and time

    func touchDown(at time: Double) {
        guard overlay == nil else { return }
        let t = min(time, clock())
        apply(session.tap(at: t), at: t)
    }

    func tick(to time: Double) {
        guard overlay != .paused else { return }
        let events = session.advance(to: time)
        if !events.isEmpty { apply(events, at: time) }
        if let pending = pendingOverlay, time >= pendingOverlayDue {
            overlay = pending
            pendingOverlay = nil
        }
        texts.removeAll { time - $0.born > Self.textLifetime }
    }

    // MARK: - Drawing snapshot

    /// What the dial should show at `now`. The needle is extrapolated from the last simulated
    /// moment so the picture is never a frame behind the clock that judges touches.
    func frame(at now: Double) -> DialFrame {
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

        let tint: DialFrame.NeedleTint =
            if now - lastMissAt < Self.missTintDuration { .miss }
            else if now - lastHitAt < Self.hitFlashDuration { .flash }
            else { .normal }

        let labels = texts.compactMap { text -> DialFrame.TextSprite? in
            let age = (now - text.born) / Self.textLifetime
            guard age >= 0, age < 1 else { return nil }
            return .init(text: text.text, style: text.style, angle: text.angle, age: age)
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
            time: now
        )
    }

    // MARK: - Events

    private func apply(_ events: [GameEvent], at time: Double) {
        for event in events {
            switch event {
            case .started:
                break

            case let .hit(ball, points, perfect, combo):
                progress.registerPop()
                hitCount += 1
                lastHitAt = time
                texts.append(FloatingText(text: "+\(points)", style: .points, angle: session.balls[ball].angle, born: time))
                if perfect {
                    texts.append(FloatingText(text: String(localized: "MÜKEMMEL!"), style: .perfect, angle: nil, born: time))
                } else if combo >= 3 {
                    texts.append(FloatingText(text: String(localized: "KOMBO x\(combo)"), style: .combo, angle: nil, born: time))
                }

            case let .miss(kind, ball):
                missCount += 1
                lastMissAt = time
                let label = switch kind {
                case .early: String(localized: "ERKEN!")
                case .late: String(localized: "GEÇ!")
                case .passed: String(localized: "KAÇTI!")
                }
                let angle = ball.map { session.balls[$0].angle } ?? session.needleAngle
                texts.append(FloatingText(text: label, style: .miss, angle: angle, born: time))

            case let .levelCleared(bonus, stars):
                progress.levelCleared(session.level)
                if progress.record(score: session.score, maxCombo: session.maxCombo) { newRecordThisRun = true }
                store.save(progress)
                texts.append(FloatingText(text: String(localized: "KİLİT AÇILDI!"), style: .unlocked, angle: nil, born: time))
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

    private func schedule(_ next: GameOverlay, at due: Double) {
        pendingOverlay = next
        pendingOverlayDue = due
    }

    private func refreshHUD() {
        let next = GameHUD(
            level: session.level,
            ballsLeft: session.aliveCount,
            score: session.score,
            highScore: max(progress.highScore, session.score),
            lives: session.lives,
            combo: session.combo
        )
        if next != hud { hud = next }
    }
}
