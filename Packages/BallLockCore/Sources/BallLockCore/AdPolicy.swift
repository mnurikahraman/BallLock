/// When the game may show ads, and when a run may be continued. Pure rules, no SDK.
///
/// - Interstitials only appear when the player leaves a game-over card, never mid-level or on
///   a clear, at most once every `interstitialEvery` game overs and `interstitialCooldown` seconds,
///   and never before the player has reached `interstitialFromLevel`.
/// - A campaign run can be continued once (`maxRevivesPerRun`) with `reviveLives` lives. Without
///   the remove-ads purchase it costs a rewarded ad the player chooses to watch; with it, it is free.
/// - The daily lock is never continued, so daily scores stay comparable.
public enum AdPolicy {
    public static let interstitialEvery = 3
    public static let interstitialCooldown = 150.0
    public static let interstitialFromLevel = 4
    public static let maxRevivesPerRun = 1
    public static let reviveLives = 1

    public static func shouldShowInterstitial(
        gameOversSinceLastAd: Int,
        secondsSinceLastAd: Double,
        bestLevel: Int,
        adsRemoved: Bool
    ) -> Bool {
        guard !adsRemoved, bestLevel >= interstitialFromLevel else { return false }
        return gameOversSinceLastAd >= interstitialEvery && secondsSinceLastAd >= interstitialCooldown
    }

    public static func canRevive(revivesUsed: Int, isDaily: Bool) -> Bool {
        !isDaily && revivesUsed < maxRevivesPerRun
    }

    public static func reviveNeedsAd(adsRemoved: Bool) -> Bool {
        !adsRemoved
    }
}
