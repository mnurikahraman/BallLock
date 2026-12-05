/// What a ball does when it is tapped. See docs/PLAN.md section 4.
public enum BallKind: String, CaseIterable, Codable, Sendable {
    /// Plain red ball.
    case normal
    /// Pays double points.
    case gold
    /// Slows the needle for a few seconds.
    case ice
    /// Needs two hits: the first one cracks it.
    case double
    /// Must not be tapped; it does not need to be popped to clear the level.
    case bomb

    /// Bombs are hazards, every other kind must be popped.
    public var isTarget: Bool { self != .bomb }

    public var hitsNeeded: Int { self == .double ? 2 : 1 }

    /// The level that introduces this kind (always shows one), nil for normal balls.
    public var introLevel: Int? {
        switch self {
        case .normal: nil
        case .gold: 3
        case .ice: 4
        case .double: 7
        case .bomb: 8
        }
    }

    /// The kind first shown at `level`, if any.
    public static func introduced(at level: Int) -> BallKind? {
        allCases.first { $0.introLevel == level }
    }
}

/// How many special balls a random level gets and which kinds they are.
public enum SpecialBalls {
    public static let maxBombs = 2
    /// A level always keeps at least this many target balls.
    public static let minTargets = 3

    /// Kinds already introduced at `level`.
    public static func unlocked(at level: Int) -> [BallKind] {
        BallKind.allCases.filter { kind in kind.introLevel.map { $0 <= level } ?? false }
    }

    public static func count(level: Int, ballCount: Int) -> Int {
        guard level >= 3 else { return 0 }
        return max(0, min((ballCount - 1) / 2, 1 + (level - 3) / 4))
    }

    /// One kind per ball. The level's newly introduced kind, if any, is always included.
    public static func assign(
        level: Int,
        ballCount: Int,
        using rng: inout some RandomNumberGenerator
    ) -> [BallKind] {
        var kinds = Array(repeating: BallKind.normal, count: ballCount)
        let specials = count(level: level, ballCount: ballCount)
        let pool = unlocked(at: level)
        guard specials > 0, !pool.isEmpty else { return kinds }

        var slots = Array(0..<ballCount)
        slots.shuffle(using: &rng)
        var bombs = 0
        for (n, slot) in slots.prefix(specials).enumerated() {
            var kind = n == 0 ? (BallKind.introduced(at: level) ?? pool.randomElement(using: &rng) ?? .gold)
                              : (pool.randomElement(using: &rng) ?? .gold)
            if kind == .bomb, bombs >= maxBombs || ballCount - (bombs + 1) < minTargets {
                kind = .gold
            }
            if kind == .bomb { bombs += 1 }
            kinds[slot] = kind
        }
        return kinds
    }
}
