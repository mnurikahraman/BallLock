/// The self-playing dial on the menu screen: pops every ball exactly as the needle reaches it.
public struct DemoPlayer: Sendable {
    public static let speed = 1.25
    public static let minGap = 0.9
    /// Ball `i` starts appearing `i * spawnStagger` seconds after a reset.
    public static let spawnStagger = 0.07
    public static let spawnDuration = 1 / 3.5
    /// Pause between the last pop and the next round.
    public static let restartDelay = 1.1
    static let popCutoff = 0.5

    public private(set) var balls: [Ball] = []
    public private(set) var needleAngle = 0.0
    public private(set) var direction = 1
    /// Seconds since the current round began.
    public private(set) var elapsed = 0.0
    private var restartTimer = 0.0

    public init(using rng: inout some RandomNumberGenerator) {
        reset(using: &rng)
    }

    public mutating func reset(using rng: inout some RandomNumberGenerator) {
        let count = 4 + Int.random(in: 0...1, using: &rng)
        let angles = LevelGenerator.angles(count: count, minGap: Self.minGap, level: 2, using: &rng)
        balls = angles.map { Ball(angle: $0) }
        needleAngle = LevelGenerator.needleStart(for: angles)
        direction = 1
        elapsed = 0
        restartTimer = 0
        resetDistances()
    }

    /// 0…1 grow-in progress of ball `index` for the spawn animation.
    public func spawnProgress(ofBall index: Int) -> Double {
        min(1, max(0, (elapsed - Double(index) * Self.spawnStagger) / Self.spawnDuration))
    }

    /// Advances the demo; returns the index of a ball popped during this step, if any.
    @discardableResult
    public mutating func update(dt: Double, using rng: inout some RandomNumberGenerator) -> Int? {
        elapsed += dt
        needleAngle = DialMath.wrap(needleAngle + Double(direction) * Self.speed * dt)

        if !balls.contains(where: \.isAlive) {
            restartTimer -= dt
            if restartTimer <= 0 { reset(using: &rng) }
            return nil
        }

        for i in balls.indices where balls[i].isAlive {
            let d = DialMath.wrap(balls[i].angle - needleAngle) * Double(direction)
            if balls[i].lastDistance > 0, d <= 0, d > -Self.popCutoff, spawnProgress(ofBall: i) >= 1 {
                balls[i].isAlive = false
                direction = -direction
                resetDistances()
                if !balls.contains(where: \.isAlive) { restartTimer = Self.restartDelay }
                return i
            }
            balls[i].lastDistance = d
        }
        return nil
    }

    private mutating func resetDistances() {
        for i in balls.indices {
            balls[i].lastDistance = DialMath.wrap(balls[i].angle - needleAngle) * Double(direction)
        }
    }
}
