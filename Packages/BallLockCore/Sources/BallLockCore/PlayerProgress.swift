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
    /// Day (`DailyLock.dayNumber`) the daily results below belong to; -1 = none yet.
    public var dailyDay = -1
    public var dailyBestScore = 0
    /// 0 = played but not cleared.
    public var dailyBestStars = 0
    /// Consecutive days with a cleared daily lock, ending at `lastDailyClearDay`.
    public var dailyStreak = 0
    public var bestDailyStreak = 0
    public var lastDailyClearDay = -1
    /// Best stars (1–3) per cleared campaign level.
    public var levelStars: [Int: Int] = [:]
    /// The first-launch welcome card was shown.
    public var welcomeSeen = false

    public init() {}

    /// Levels the player may pick from the level list: everything up to the furthest one reached.
    public func isUnlocked(_ level: Int) -> Bool { level >= 1 && level <= bestLevel }

    /// Best stars for a campaign level, 0 when it has not been cleared.
    public func stars(for level: Int) -> Int { levelStars[level] ?? 0 }

    /// Stores a daily attempt (stars 0 = failed); returns true when it beats today's best score.
    @discardableResult
    public mutating func recordDaily(day: Int, score: Int, stars: Int) -> Bool {
        if dailyDay != day {
            dailyDay = day
            dailyBestScore = 0
            dailyBestStars = 0
        }
        let better = score > dailyBestScore
        dailyBestScore = max(dailyBestScore, score)
        dailyBestStars = max(dailyBestStars, stars)
        if stars > 0, lastDailyClearDay != day {
            dailyStreak = lastDailyClearDay == day - 1 ? dailyStreak + 1 : 1
            lastDailyClearDay = day
            bestDailyStreak = max(bestDailyStreak, dailyStreak)
        }
        return better
    }

    /// The streak still alive on `today` (cleared today or yesterday), else 0.
    public func dailyStreak(on today: Int) -> Int {
        lastDailyClearDay >= today - 1 ? dailyStreak : 0
    }

    /// Today's best score and stars, nil when today's lock has not been played.
    public func dailyResult(on today: Int) -> (score: Int, stars: Int)? {
        dailyDay == today ? (dailyBestScore, dailyBestStars) : nil
    }

    public mutating func registerPop() { totalPops += 1 }

    public mutating func levelCleared(_ clearedLevel: Int, stars: Int = 0) {
        if stars > 0 { levelStars[clearedLevel] = max(self.stars(for: clearedLevel), min(stars, 3)) }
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
        fresh.welcomeSeen = welcomeSeen
        self = fresh
    }

    private enum CodingKeys: String, CodingKey {
        case highScore, level, bestLevel, totalPops, bestCombo, soundOn, vibrationOn
        case dailyDay, dailyBestScore, dailyBestStars, dailyStreak, bestDailyStreak, lastDailyClearDay
        case levelStars, welcomeSeen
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
        dailyDay = try c.decodeIfPresent(Int.self, forKey: .dailyDay) ?? -1
        dailyBestScore = try c.decodeIfPresent(Int.self, forKey: .dailyBestScore) ?? 0
        dailyBestStars = try c.decodeIfPresent(Int.self, forKey: .dailyBestStars) ?? 0
        dailyStreak = try c.decodeIfPresent(Int.self, forKey: .dailyStreak) ?? 0
        bestDailyStreak = try c.decodeIfPresent(Int.self, forKey: .bestDailyStreak) ?? 0
        lastDailyClearDay = try c.decodeIfPresent(Int.self, forKey: .lastDailyClearDay) ?? -1
        levelStars = try c.decodeIfPresent([Int: Int].self, forKey: .levelStars) ?? [:]
        welcomeSeen = try c.decodeIfPresent(Bool.self, forKey: .welcomeSeen) ?? false
    }
}
