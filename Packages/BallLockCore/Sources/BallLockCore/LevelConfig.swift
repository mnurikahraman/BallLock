/// Difficulty parameters for one level. Ported 1:1 from the HTML prototype's `levelCfg`.
public struct LevelConfig: Equatable, Sendable {
    /// Ball radius as a share of the dial radius.
    public static let ballRadiusRatio = 0.078
    /// Approximate angular half-size of a ball, in radians.
    public static let ballAngularHalfSize = ballRadiusRatio

    public let level: Int
    /// Needle speed at the start of the level, rad/s.
    public let speed: Double
    /// Relative speed gain per hit within the level (0 before level 4).
    public let speedRampPerHit: Double
    /// Upper bound for the needle speed within the level, rad/s.
    public let maxSpeed: Double
    /// Half-width of the hit window, in radians.
    public let hitWindow: Double
    /// Half-width of the "perfect" window, in radians.
    public let perfectWindow: Double
    /// Minimum angular gap between balls so hit windows never overlap.
    public let minGap: Double
    public let ballCount: Int
    /// Every 10 levels form a chapter with its own vault look (0-based).
    public var chapter: Int { (level - 1) / 10 }

    public init(level rawLevel: Int) {
        let level = max(1, rawLevel)
        let l = Double(level)
        let ball = Self.ballAngularHalfSize

        self.level = level
        speed = min(1.4 + 0.1 * (l - 1), 3.0)
        speedRampPerHit = level >= 4 ? min(0.01 + 0.004 * (l - 4), 0.035) : 0
        maxSpeed = min(speed * 1.2, 3.4)
        let halfTime = max(0.08, 0.13 - 0.00325 * (l - 1))
        hitWindow = max(ball * 1.05, min(speed * halfTime, ball * 2.8))
        perfectWindow = max(hitWindow * 0.32, 0.022)
        minGap = max(2 * hitWindow + 0.16, maxSpeed * 0.22)

        var count = level <= 3 ? level + 3 : min(9, 6 + (level - 3) / 2)
        let fitting = Int((DialMath.tau * 0.86 / minGap).rounded(.down))
        count = max(3, min(count, fitting))
        ballCount = count
    }
}
