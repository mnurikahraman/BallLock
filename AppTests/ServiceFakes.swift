@testable import BallLock

@MainActor
final class FakeAds: AdServing {
    var privacyOptionsRequired = false
    var rewardEarned = true
    private(set) var started = 0
    private(set) var interstitialsShown = 0
    private(set) var rewardedShown = 0

    func start() async { started += 1 }
    func showInterstitial() async { interstitialsShown += 1 }
    func showRewarded() async -> Bool {
        rewardedShown += 1
        return rewardEarned
    }
    func presentPrivacyOptions() async {}
}

@MainActor
final class FakePurchases: PurchaseServing {
    var adsRemoved = false
    var removeAdsPrice: String? = "₺79,99"
    var outcome = PurchaseOutcome.purchased
    private var onChange: (@MainActor (Bool) -> Void)?

    func start(onChange: @escaping @MainActor (Bool) -> Void) async {
        self.onChange = onChange
    }

    func buyRemoveAds() async -> PurchaseOutcome {
        if outcome == .purchased { adsRemoved = true }
        return outcome
    }

    func restore() async -> Bool { adsRemoved }

    /// A transaction arriving later (refund, Ask to Buy approval, another device).
    func deliver(owned: Bool) {
        adsRemoved = owned
        onChange?(owned)
    }
}

@MainActor
final class FakeLeaderboards: LeaderboardServing {
    private(set) var authenticated = 0
    private(set) var submitted: [(Int, Leaderboard)] = []
    var playerName: String?
    var page: LeaderboardPage?
    private var onChange: (@MainActor (String?) -> Void)?

    func authenticate(onChange: @escaping @MainActor (String?) -> Void) {
        authenticated += 1
        self.onChange = onChange
    }

    /// Simulates Game Center finishing sign-in.
    func signIn(as name: String?) {
        playerName = name
        onChange?(name)
    }

    func submit(_ score: Int, to board: Leaderboard) { submitted.append((score, board)) }
    func loadTop(_ board: Leaderboard, count: Int) async -> LeaderboardPage? { playerName == nil ? nil : page }
    func showLeaderboards() {}
}
