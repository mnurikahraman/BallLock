import os
import StoreKit

enum PurchaseOutcome: Equatable, Sendable {
    case purchased
    case cancelled
    case pending
    case failed
}

/// The one in-app purchase: "Reklamsız" (non-consumable).
@MainActor
protocol PurchaseServing: AnyObject {
    var adsRemoved: Bool { get }
    /// Localised price from the App Store; nil until the product has loaded.
    var removeAdsPrice: String? { get }
    /// Loads the product and current entitlements, then keeps listening for transactions
    /// (Ask to Buy approvals, refunds, purchases on other devices) and reports ownership changes.
    func start(onChange: @escaping @MainActor (Bool) -> Void) async
    func buyRemoveAds() async -> PurchaseOutcome
    /// "Satın alımları geri yükle": syncs with the App Store; true when the purchase is owned.
    func restore() async -> Bool
}

private let storeLog = Logger(subsystem: "com.balllock.app", category: "store")

/// StoreKit 2. Locally the products come from Support/BallLock.storekit (scheme setting).
@MainActor
final class AppStorePurchases: PurchaseServing {
    static let removeAdsID = "com.balllock.app.removeads"

    private(set) var adsRemoved = false
    private(set) var removeAdsPrice: String?
    private var product: Product?
    private var updates: Task<Void, Never>?
    private var onChange: (@MainActor (Bool) -> Void)?

    func start(onChange: @escaping @MainActor (Bool) -> Void) async {
        self.onChange = onChange
        if updates == nil {
            updates = Task { [weak self] in
                for await result in Transaction.updates {
                    await self?.handle(result)
                }
            }
        }
        do {
            product = try await Product.products(for: [Self.removeAdsID]).first
            removeAdsPrice = product?.displayPrice
        } catch {
            storeLog.error("Products could not be loaded: \(error.localizedDescription, privacy: .public)")
        }
        await refreshEntitlements()
    }

    func buyRemoveAds() async -> PurchaseOutcome {
        if product == nil {
            product = try? await Product.products(for: [Self.removeAdsID]).first
            removeAdsPrice = product?.displayPrice
        }
        guard let product else { return .failed }
        do {
            switch try await product.purchase() {
            case let .success(verification):
                guard case let .verified(transaction) = verification else { return .failed }
                await transaction.finish()
                setOwned(true)
                return .purchased
            case .userCancelled:
                return .cancelled
            case .pending:
                return .pending
            @unknown default:
                return .failed
            }
        } catch {
            storeLog.error("Purchase failed: \(error.localizedDescription, privacy: .public)")
            return .failed
        }
    }

    func restore() async -> Bool {
        do {
            try await AppStore.sync()
        } catch {
            storeLog.error("Restore failed: \(error.localizedDescription, privacy: .public)")
        }
        await refreshEntitlements()
        return adsRemoved
    }

    private func handle(_ result: VerificationResult<Transaction>) async {
        guard case let .verified(transaction) = result else { return }
        await transaction.finish()
        await refreshEntitlements()
    }

    private func refreshEntitlements() async {
        var owned = false
        for await result in Transaction.currentEntitlements {
            if case let .verified(transaction) = result,
               transaction.productID == Self.removeAdsID,
               transaction.revocationDate == nil {
                owned = true
            }
        }
        setOwned(owned)
    }

    private func setOwned(_ owned: Bool) {
        guard owned != adsRemoved else { return }
        adsRemoved = owned
        onChange?(owned)
    }
}

/// No store: unit tests and debug screenshot scenes.
@MainActor
final class NoPurchases: PurchaseServing {
    var adsRemoved: Bool { false }
    var removeAdsPrice: String? { nil }
    func start(onChange: @escaping @MainActor (Bool) -> Void) async {}
    func buyRemoveAds() async -> PurchaseOutcome { .failed }
    func restore() async -> Bool { false }
}
