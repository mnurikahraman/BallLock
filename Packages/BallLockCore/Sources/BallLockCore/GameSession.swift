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
    public let angle: Double
    public internal(set) var isAlive = true
    /// Signed distance at the last check, used to detect a ball leaving the window.
    var lastDistance = 0.0

    public init(angle: Double) { self.angle = angle }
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

    public init() {}

    public var aliveCount: Int { balls.reduce(0) { $0 + ($1.isAlive ? 1 : 0) } }

    /// Positive when the ball is ahead of the needle in its current direction.
    public func signedDistance(to ball: Ball) -> Double {
        DialMath.wrap(ball.angle - needleAngle) * Double(direction)
    }

    /// True while a tap would pop this ball (used for the highlight ring).
    public func isInHitWindow(_ ball: Ball) -> Bool {
        phase == .playing && ball.isAlive && abs(signedDistance(to: ball)) <= config.hitWindow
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
        balls = layout.angles.map { Ball(angle: $0) }
        needleAngle = LevelGenerator.needleStart(for: layout.angles)
        direction = layout.direction
        speed = config.speed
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
        for i in balls.indices where balls[i].isAlive {
            let signed = signedDistance(to: balls[i])
            if abs(signed) < nearestAbs {
                nearest = i
                nearestAbs = abs(signed)
                nearestSigned = signed
            }
        }

        var events: [GameEvent] = []
        if let i = nearest, nearestAbs <= config.hitWindow {
            hit(i, distance: nearestAbs, events: &events)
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
        balls[index].isAlive = false
        let perfect = distance <= config.perfectWindow
        combo += 1
        maxCombo = max(maxCombo, combo)
        let points = Self.basePoints
            + (perfect ? Self.perfectBonus : 0)
            + min(combo - 1, Self.comboStepCap) * Self.comboStep
        score += points
        if perfect { perfects += 1 }
        direction = -direction // core rule: always reverse after a hit
        speed = min(speed * (1 + config.speedRampPerHit), config.maxSpeed)
        events.append(.hit(ball: index, points: points, perfect: perfect, combo: combo))

        if aliveCount == 0 {
            phase = .cleared
            let bonus = Self.levelBonusPerLevel * level + lives * Self.levelBonusPerLife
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

    private mutating func move(by dt: Double) {
        needleAngle = DialMath.wrap(needleAngle + Double(direction) * speed * dt)
    }

    private mutating func resetDistances() {
        for i in balls.indices { balls[i].lastDistance = signedDistance(to: balls[i]) }
    }
}
