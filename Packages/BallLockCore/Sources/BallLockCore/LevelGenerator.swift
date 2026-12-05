/// Ball positions, kinds and the needle's starting direction for one level.
public struct LevelLayout: Equatable, Sendable {
    public var angles: [Double]
    /// +1 clockwise, -1 counter-clockwise.
    public var direction: Int
    /// One per angle; missing entries are normal balls.
    public var kinds: [BallKind]
    /// The ring (and its balls) turns at this rate, rad/s, clockwise positive.
    public var ringSpin: Double
    public var isBoss: Bool

    public init(angles: [Double], direction: Int, kinds: [BallKind] = [], ringSpin: Double = 0, isBoss: Bool = false) {
        self.angles = angles
        self.direction = direction >= 0 ? 1 : -1
        self.kinds = angles.indices.map { $0 < kinds.count ? kinds[$0] : .normal }
        self.ringSpin = ringSpin
        self.isBoss = isBoss
    }
}

/// Random level layouts. Ported from the prototype's `genAngles` / `makeBalls`.
public enum LevelGenerator {
    /// Level 1 is always four evenly spaced balls.
    public static let firstLevelAngles: [Double] = [0, 0.5, 1, 1.5].map { DialMath.wrap($0 * .pi) }

    public static func layout(
        for config: LevelConfig,
        using rng: inout some RandomNumberGenerator
    ) -> LevelLayout {
        if BossLock.isBoss(level: config.level) {
            return BossLock.layout(for: config, using: &rng)
        }
        let angles = angles(count: config.ballCount, minGap: config.minGap, level: config.level, using: &rng)
        let reversed = config.level >= 6 && Double.random(in: 0..<1, using: &rng) < 0.5
        let kinds = SpecialBalls.assign(level: config.level, ballCount: angles.count, using: &rng)
        return LevelLayout(angles: angles, direction: reversed ? -1 : 1, kinds: kinds)
    }

    /// `count` angles, each at least `minGap` from its neighbours; the remaining slack is
    /// spread with random weights so spacing feels irregular.
    public static func angles(
        count: Int,
        minGap: Double,
        level: Int,
        using rng: inout some RandomNumberGenerator
    ) -> [Double] {
        if level == 1 { return firstLevelAngles }
        guard count > 0 else { return [] }
        let slack = max(0, DialMath.tau - Double(count) * minGap)
        let weights = (0..<count).map { _ in 0.25 + Double.random(in: 0..<1, using: &rng) }
        let sum = weights.reduce(0, +)
        var angle = Double.random(in: 0..<DialMath.tau, using: &rng)
        var result: [Double] = []
        result.reserveCapacity(count)
        for weight in weights {
            result.append(DialMath.wrap(angle))
            angle += minGap + slack * weight / sum
        }
        return result
    }

    /// The needle starts in the middle of the widest empty arc.
    public static func needleStart(for angles: [Double]) -> Double {
        guard !angles.isEmpty else { return 0 }
        let sorted = angles.sorted()
        var bestGap = -1.0
        var start = 0.0
        for (i, angle) in sorted.enumerated() {
            let next = i + 1 < sorted.count ? sorted[i + 1] : sorted[0] + DialMath.tau
            let gap = next - angle
            if gap > bestGap {
                bestGap = gap
                start = angle
            }
        }
        return DialMath.wrap(start + bestGap / 2)
    }
}

/// Deterministic SplitMix64 generator for tests and shared (e.g. daily) levels.
public struct SeededGenerator: RandomNumberGenerator, Sendable {
    private var state: UInt64

    public init(seed: UInt64) { state = seed }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
