/// Every fifth level is a hand-patterned "boss lock" whose ring turns while you play.
public enum BossLock {
    public enum Pattern: Int, CaseIterable, Sendable {
        /// Evenly spaced plain balls.
        case wheel
        /// Evenly spaced, every other ball gold.
        case crown
        /// Balls in tight pairs, the second of each pair a double ball.
        case twins
        /// Evenly spaced, every other ball a bomb.
        case minefield
    }

    public static let interval = 5
    public static let bonusMultiplier = 2

    public static func isBoss(level: Int) -> Bool {
        level >= interval && level % interval == 0
    }

    /// Bosses cycle through the patterns: 5 wheel, 10 crown, 15 twins, 20 minefield, 25 wheel…
    public static func pattern(for level: Int) -> Pattern {
        let index = max(0, level / interval - 1) % Pattern.allCases.count
        return Pattern.allCases[index]
    }

    /// Ring rotation speed in rad/s; the sign alternates from boss to boss.
    public static func ringSpin(for config: LevelConfig) -> Double {
        let k = max(0, config.level / interval - 1)
        let magnitude = min(0.25 + 0.03 * Double(k), config.speed * 0.3)
        return k % 2 == 0 ? magnitude : -magnitude
    }

    public static func layout(
        for config: LevelConfig,
        using rng: inout some RandomNumberGenerator
    ) -> LevelLayout {
        let n = config.ballCount
        let pattern = pattern(for: config.level)
        let base = Double.random(in: 0..<DialMath.tau, using: &rng)
        var angles: [Double] = []
        var kinds: [BallKind] = []

        switch pattern {
        case .wheel, .crown, .minefield:
            for i in 0..<n {
                angles.append(DialMath.wrap(base + Double(i) * DialMath.tau / Double(n)))
                let odd = i % 2 == 1
                switch pattern {
                case .crown: kinds.append(odd ? .normal : .gold)
                // An odd count would put two bombs side by side at the seam; the last one stays a target.
                case .minefield: kinds.append(odd && i != n - 1 ? .bomb : .normal)
                default: kinds.append(.normal)
                }
            }
        case .twins:
            let pairs = (n + 1) / 2
            for i in 0..<n {
                let pair = Double(i / 2) * DialMath.tau / Double(pairs)
                angles.append(DialMath.wrap(base + pair + (i % 2 == 1 ? config.minGap : 0)))
                kinds.append(i % 2 == 1 ? .double : .normal)
            }
        }

        let reversed = config.level >= 6 && Double.random(in: 0..<1, using: &rng) < 0.5
        return LevelLayout(
            angles: angles,
            direction: reversed ? -1 : 1,
            kinds: kinds,
            ringSpin: ringSpin(for: config),
            isBoss: true
        )
    }
}
