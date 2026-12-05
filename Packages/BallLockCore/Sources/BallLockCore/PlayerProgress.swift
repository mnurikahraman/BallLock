/// Everything kept between launches. Decoding tolerates missing keys so older saves keep loading.
public struct PlayerProgress: Codable, Equatable, Sendable {
    public var highScore = 0
    /// The level the player continues from.
    public var level = 1
    public var bestLevel = 1
    public var totalPops = 0
    public var bestCombo = 0
    public var soundOn = true
    public var vibrationOn = true

    public init() {}

    public mutating func registerPop() { totalPops += 1 }

    public mutating func levelCleared(_ clearedLevel: Int) {
        level = clearedLevel + 1
        bestLevel = max(bestLevel, clearedLevel + 1)
    }

    /// Stores the run's score and combo; returns true when the score is a new high score.
    @discardableResult
    public mutating func record(score: Int, maxCombo: Int) -> Bool {
        bestCombo = max(bestCombo, maxCombo)
        guard score > highScore else { return false }
        highScore = score
        return true
    }

    /// Clears progress and records but keeps the sound and vibration settings.
    public mutating func resetProgress() {
        var fresh = PlayerProgress()
        fresh.soundOn = soundOn
        fresh.vibrationOn = vibrationOn
        self = fresh
    }

    private enum CodingKeys: String, CodingKey {
        case highScore, level, bestLevel, totalPops, bestCombo, soundOn, vibrationOn
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        highScore = try c.decodeIfPresent(Int.self, forKey: .highScore) ?? 0
        level = max(1, try c.decodeIfPresent(Int.self, forKey: .level) ?? 1)
        bestLevel = max(level, try c.decodeIfPresent(Int.self, forKey: .bestLevel) ?? 1)
        totalPops = try c.decodeIfPresent(Int.self, forKey: .totalPops) ?? 0
        bestCombo = try c.decodeIfPresent(Int.self, forKey: .bestCombo) ?? 0
        soundOn = try c.decodeIfPresent(Bool.self, forKey: .soundOn) ?? true
        vibrationOn = try c.decodeIfPresent(Bool.self, forKey: .vibrationOn) ?? true
    }
}
