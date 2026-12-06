public enum GamePhase: Equatable, Sendable {
    /// Level shown, waiting for the first tap.
    case ready
    case playing
    /// Every ball popped.
    case cleared
    /// No lives left.
    case over
}

public enum StartMode: Equatable, Sendable {
    /// Fresh run: score and best combo reset.
    case new
    /// Replay the current level from the score it started with.
    case restart
    /// Continue to another level, keeping the score.
    case next
}

public enum MissKind: Equatable, Sendable {
    /// Tapped while the nearest ball was still ahead of the window ("ERKEN!").
    case early
    /// Tapped after the nearest ball left the window ("GEÇ!").
    case late
    /// A ball left the window without a tap ("KAÇTI!").
    case passed
    /// Tapped a bomb ("BOMBA!").
    case bomb
}

/// What happened during a `tap` or `advance`, for the app to turn into effects and sound.
public enum GameEvent: Equatable, Sendable {
    case started
    case hit(ball: Int, points: Int, perfect: Bool, combo: Int)
    case miss(MissKind, ball: Int?)
    case levelCleared(bonus: Int, stars: Int)
    case gameOver
}

public struct Ball: Equatable, Sendable {
    /// Position on the ring, in the ring's own frame (see `GameSession.ringAngle`).
    public let angle: Double
    public let kind: BallKind
    public internal(set) var isAlive = true
    public internal(set) var hitsLeft: Int
    /// Set by the first hit on a double ball: it cannot be hit or missed again until the
    /// needle has left its window, so the reversal right after the hit is not a "KAÇTI!".
    public internal(set) var isGuarded = false
    /// Signed distance at the last check, used to detect a ball leaving the window.
    var lastDistance = 0.0

    public init(angle: Double, kind: BallKind = .normal) {
        self.angle = angle
        self.kind = kind
        hitsLeft = kind.hitsNeeded
    }

    /// A double ball that has taken its first hit.
    public var isCracked: Bool { kind == .double && hitsLeft < kind.hitsNeeded }
}

/// The rules of one level, driven by an external clock (seconds, any origin).
/// Ported from the HTML prototype; see docs/PLAN.md section 2.
public struct GameSession: Sendable {
    public static let startingLives = 3
    /// Longest simulated step per `advance` call; time beyond it is dropped (frame hitches).
    public static let maxStep = 0.05
    /// A tap may be judged at most this far before the last simulated moment.
    public static let maxTapRewind = 0.034
    /// Balls further than this behind the needle no longer count as "passed".
    public static let passCutoff = 1.2

    public static let basePoints = 100
    public static let perfectBonus = 100
    public static let comboStep = 20
    public static let comboStepCap = 20
    public static let levelBonusPerLevel = 250
    public static let levelBonusPerLife = 150
    public static let goldMultiplier = 2
    /// An ice ball slows the needle to this share of its speed…
    public static let iceSlowFactor = 0.55
    /// …for this many seconds.
    public static let iceDuration = 2.5

    public private(set) var phase: GamePhase = .ready
    public private(set) var level = 1
    public private(set) var config = LevelConfig(level: 1)
    public private(set) var balls: [Ball] = []
    public private(set) var needleAngle = 0.0
    public private(set) var direction = 1
    public private(set) var speed = 0.0
    public private(set) var lives = GameSession.startingLives
    public private(set) var score = 0
    public private(set) var levelStartScore = 0
    public private(set) var combo = 0
    public private(set) var maxCombo = 0
    public private(set) var perfects = 0
    public private(set) var lastBonus = 0
    public private(set) var simTime = 0.0
    /// Rotation of the ring and its balls; ball and needle angles are in the ring's frame.
    public private(set) var ringAngle = 0.0
    public private(set) var ringSpin = 0.0
    public private(set) var isBoss = false
    /// The needle runs slowed (ice ball) until this moment.
    public private(set) var slowUntil = -Double.infinity

    public init() {}

    /// Target balls still to pop (bombs do not count).
    public var aliveCount: Int { balls.reduce(0) { $0 + ($1.isAlive && $1.kind.isTarget ? 1 : 0) } }

    /// The needle's speed right now, including an ice slow-down.
    public var currentSpeed: Double { isSlowed ? speed * Self.iceSlowFactor : speed }

    public var isSlowed: Bool { simTime < slowUntil }

    /// 1 right after an ice hit, falling to 0 when the slow-down ends.
    public func slowRemaining(at time: Double) -> Double {
        guard slowUntil > time else { return 0 }
        return min(1, (slowUntil - time) / Self.iceDuration)
    }

    /// Screen angle of a ball / of the needle (ring frame plus ring rotation).
    public func worldAngle(of ball: Ball) -> Double { DialMath.wrap(ball.angle + ringAngle) }
    public var worldNeedleAngle: Double { DialMath.wrap(needleAngle + ringAngle) }

    /// Positive when the ball is ahead of the needle in its current direction.
    public func signedDistance(to ball: Ball) -> Double {
        DialMath.wrap(ball.angle - needleAngle) * Double(direction)
    }

    /// True while a tap would pop this ball (used for the highlight ring).
    public func isInHitWindow(_ ball: Ball) -> Bool {
        phase == .playing && ball.isAlive && !ball.isGuarded && abs(signedDistance(to: ball)) <= config.hitWindow
    }

    // MARK: - Starting

    public mutating func start(level: Int, mode: StartMode, using rng: inout some RandomNumberGenerator) {
        let layout = LevelGenerator.layout(for: LevelConfig(level: level), using: &rng)
        start(level: level, mode: mode, layout: layout)
    }

    public mutating func start(level: Int, mode: StartMode, layout: LevelLayout) {
        self.level = max(1, level)
        config = LevelConfig(level: self.level)
        switch mode {
        case .new:
            score = 0
            maxCombo = 0
        case .restart:
            score = levelStartScore
        case .next:
            break
        }
        levelStartScore = score
        lives = Self.startingLives
        combo = 0
        perfects = 0
        lastBonus = 0
        balls = zip(layout.angles, layout.kinds).map { Ball(angle: $0, kind: $1) }
        needleAngle = LevelGenerator.needleStart(for: layout.angles)
        direction = layout.direction
        speed = config.speed
        ringAngle = 0
        ringSpin = layout.ringSpin
        isBoss = layout.isBoss
        slowUntil = -.infinity
        phase = .ready
        resetDistances()
    }

    /// Continues a run that just ended: the same level and balls, the score kept, `lives` lives,
    /// combo reset. The next tap starts play again, as at a level start. Does nothing unless over.
    public mutating func revive(lives: Int = AdPolicy.reviveLives) {
        guard phase == .over else { return }
        self.lives = max(1, lives)
        combo = 0
        slowUntil = -.infinity
        phase = .ready
        resetDistances()
    }

    /// Call after a pause so the paused time is not simulated.
    public mutating func resume(at time: Double) {
        simTime = time
        resetDistances()
    }

    // MARK: - Input

    /// Judges a tap at the moment it happened. The first tap in `.ready` starts the level.
    @discardableResult
    public mutating func tap(at time: Double) -> [GameEvent] {
        switch phase {
        case .ready:
            phase = .playing
            simTime = time
            resetDistances()
            return [.started]
        case .playing:
            break
        case .cleared, .over:
            return []
        }

        let t = max(time, simTime - Self.maxTapRewind)
        move(by: t - simTime)
        simTime = t

        var nearest: Int?
        var nearestAbs = Double.infinity
        var nearestSigned = 0.0
        for i in balls.indices where balls[i].isAlive && !balls[i].isGuarded {
            let signed = signedDistance(to: balls[i])
            if abs(signed) < nearestAbs {
                nearest = i
                nearestAbs = abs(signed)
                nearestSigned = signed
            }
        }

        var events: [GameEvent] = []
        if let i = nearest, nearestAbs <= config.hitWindow {
            if balls[i].kind == .bomb {
                balls[i].isAlive = false
                miss(.bomb, ball: i, events: &events)
            } else {
                hit(i, distance: nearestAbs, events: &events)
            }
        } else {
            miss(nearestSigned > 0 ? .early : .late, ball: nil, events: &events)
        }
        resetDistances()
        return events
    }

    // MARK: - Time

    /// Moves the needle to `time` and reports balls that slipped past it.
    @discardableResult
    public mutating func advance(to time: Double) -> [GameEvent] {
        guard phase == .playing else { return [] }
        move(by: min(time - simTime, Self.maxStep))
        simTime = time

        var events: [GameEvent] = []
        let window = config.hitWindow
        for i in balls.indices where balls[i].isAlive {
            let d = signedDistance(to: balls[i])
            if balls[i].isGuarded || !balls[i].kind.isTarget {
                // A guarded ball is released once the needle is clear of its window.
                if abs(d) > window { balls[i].isGuarded = false }
                balls[i].lastDistance = d
                continue
            }
            let crossed = balls[i].lastDistance > -window && d <= -window && d > -Self.passCutoff
            balls[i].lastDistance = d
            if crossed {
                miss(.passed, ball: i, events: &events)
                if phase != .playing { break }
            }
        }
        return events
    }

    // MARK: - Rules

    private mutating func hit(_ index: Int, distance: Double, events: inout [GameEvent]) {
        let kind = balls[index].kind
        balls[index].hitsLeft -= 1
        if balls[index].hitsLeft <= 0 {
            balls[index].isAlive = false
        } else {
            balls[index].isGuarded = true
        }
        let perfect = distance <= config.perfectWindow
        combo += 1
        maxCombo = max(maxCombo, combo)
        var points = Self.basePoints
            + (perfect ? Self.perfectBonus : 0)
            + min(combo - 1, Self.comboStepCap) * Self.comboStep
        if kind == .gold { points *= Self.goldMultiplier }
        score += points
        if perfect { perfects += 1 }
        direction = -direction // core rule: always reverse after a hit
        speed = min(speed * (1 + config.speedRampPerHit), config.maxSpeed)
        if kind == .ice { slowUntil = simTime + Self.iceDuration }
        events.append(.hit(ball: index, points: points, perfect: perfect, combo: combo))

        if aliveCount == 0 {
            phase = .cleared
            // Bombs left on the ring are defused.
            for i in balls.indices where balls[i].isAlive { balls[i].isAlive = false }
            var bonus = Self.levelBonusPerLevel * level + lives * Self.levelBonusPerLife
            if isBoss { bonus *= BossLock.bonusMultiplier }
            lastBonus = bonus
            score += bonus
            events.append(.levelCleared(bonus: bonus, stars: lives))
        }
    }

    private mutating func miss(_ kind: MissKind, ball: Int?, events: inout [GameEvent]) {
        lives = max(0, lives - 1)
        combo = 0
        events.append(.miss(kind, ball: ball))
        if lives == 0 {
            phase = .over
            events.append(.gameOver)
        }
    }

    /// In the ring's frame the needle moves at its own speed minus the ring's spin.
    private mutating func move(by dt: Double) {
        needleAngle = DialMath.wrap(needleAngle + (Double(direction) * currentSpeed - ringSpin) * dt)
        ringAngle = DialMath.wrap(ringAngle + ringSpin * dt)
    }

    private mutating func resetDistances() {
        for i in balls.indices { balls[i].lastDistance = signedDistance(to: balls[i]) }
    }
}
