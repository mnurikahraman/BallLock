/// One shared level per calendar day: every player gets the same layout for the same day.
public enum DailyLock {
    public static let levelRange = 6...12
    /// Ring spin of a non-boss daily lock, rad/s (sign varies by day).
    public static let ringSpin = 0.2

    /// Days since 2000-01-01 in the proleptic Gregorian calendar (2000-01-01 = 0).
    /// The app passes the player's local date, so the lock changes at local midnight.
    public static func dayNumber(year: Int, month: Int, day: Int) -> Int {
        // Howard Hinnant's days_from_civil.
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let mp = (month + 9) % 12
        let doy = (153 * mp + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146_097 + doe - 719_468 - 10_957
    }

    public static func level(forDay day: Int) -> Int {
        let span = levelRange.count
        return levelRange.lowerBound + ((day % span) + span) % span
    }

    public static func seed(forDay day: Int) -> UInt64 {
        UInt64(bitPattern: Int64(day)) &* 0x9E37_79B9_7F4A_7C15 ^ 0xB411_10C4_D417_0C4B
    }

    public static func layout(forDay day: Int) -> LevelLayout {
        var rng = SeededGenerator(seed: seed(forDay: day))
        var layout = LevelGenerator.layout(for: LevelConfig(level: level(forDay: day)), using: &rng)
        if !layout.isBoss {
            layout.ringSpin = day % 2 == 0 ? ringSpin : -ringSpin
        }
        return layout
    }
}
