import AppTrackingTransparency
import GoogleMobileAds
import os
import UIKit
import UserMessagingPlatform

/// Full-screen ads. When ads appear is decided by `AdPolicy` in the game model; this only
/// gathers consent, loads and shows.
@MainActor
protocol AdServing: AnyObject {
    /// The consent tool asks for a "privacy options" entry in settings (EEA / UK players).
    var privacyOptionsRequired: Bool { get }
    /// Consent (UMP), then the App Tracking Transparency prompt, then the SDK and the first loads.
    func start() async
    /// Returns once the ad is closed, or at once when none is ready.
    func showInterstitial() async
    /// True when the player watched the ad to the end and earned the reward.
    func showRewarded() async -> Bool
    func presentPrivacyOptions() async
}

/// Ad unit ids. Debug builds use Google's public test ids so development never serves
/// (or clicks) real ads; Release builds use the BALL LOCK units of the AdMob account.
/// The app id is `GADApplicationIdentifier` in Support/Info.plist.
enum AdUnits {
    #if DEBUG
    static let interstitial = "ca-app-pub-3940256099942544/4411468910"
    static let rewarded = "ca-app-pub-3940256099942544/1712485313"
    #else
    static let interstitial = "ca-app-pub-1662369870489784/6949875436"
    static let rewarded = "ca-app-pub-1662369870489784/4790615954"
    #endif
}

private let adLog = Logger(subsystem: "com.balllock.app", category: "ads")

/// Google Mobile Ads (AdMob) with Google's consent tool (UMP). SDK callbacks arrive on the
/// main thread, so the closures handed to it stay on the main actor.
@MainActor
final class GoogleAds: NSObject, AdServing {
    private(set) var privacyOptionsRequired = false
    private var interstitial: InterstitialAd?
    private var rewarded: RewardedAd?
    private var started = false
    private var loadingInterstitial = false
    private var loadingRewarded = false
    private var rewardEarned = false
    private var dismissal: CheckedContinuation<Void, Never>?

    func start() async {
        guard !started else { return }
        await updateConsent()
        await presentConsentFormIfRequired()
        privacyOptionsRequired = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
        guard ConsentInformation.shared.canRequestAds else {
            adLog.info("Ads not requested: no consent yet")
            return
        }
        await requestTracking()
        started = true
        MobileAds.shared.start(completionHandler: nil)
        loadInterstitial()
        loadRewarded()
    }

    func showInterstitial() async {
        guard let ad = interstitial, let root = UIViewController.topMost else {
            loadInterstitial()
            return
        }
        interstitial = nil
        await present { ad.present(from: root) }
        loadInterstitial()
    }

    func showRewarded() async -> Bool {
        guard let ad = rewarded, let root = UIViewController.topMost else {
            loadRewarded()
            return false
        }
        rewarded = nil
        rewardEarned = false
        await present {
            ad.present(from: root) { [weak self] in self?.rewardEarned = true }
        }
        loadRewarded()
        return rewardEarned
    }

    func presentPrivacyOptions() async {
        guard let root = UIViewController.topMost else { return }
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            ConsentForm.presentPrivacyOptionsForm(from: root) { error in
                if let error { adLog.error("Privacy options failed: \(error.localizedDescription, privacy: .public)") }
                done.resume()
            }
        }
        privacyOptionsRequired = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
    }

    // MARK: - Consent

    private func updateConsent() async {
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            ConsentInformation.shared.requestConsentInfoUpdate(with: RequestParameters()) { error in
                if let error { adLog.error("Consent update failed: \(error.localizedDescription, privacy: .public)") }
                done.resume()
            }
        }
    }

    private func presentConsentFormIfRequired() async {
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            ConsentForm.loadAndPresentIfRequired(from: UIViewController.topMost) { error in
                if let error { adLog.error("Consent form failed: \(error.localizedDescription, privacy: .public)") }
                done.resume()
            }
        }
    }

    /// The system prompt appears only once; later calls return the stored answer.
    private func requestTracking() async {
        guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else { return }
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            ATTrackingManager.requestTrackingAuthorization { @Sendable _ in done.resume() }
        }
    }

    // MARK: - Loading and showing

    private func loadInterstitial() {
        guard started, interstitial == nil, !loadingInterstitial else { return }
        loadingInterstitial = true
        InterstitialAd.load(with: AdUnits.interstitial, request: Request()) { [weak self] ad, error in
            guard let self else { return }
            loadingInterstitial = false
            if let error { adLog.error("Interstitial load failed: \(error.localizedDescription, privacy: .public)") }
            ad?.fullScreenContentDelegate = self
            interstitial = ad
        }
    }

    private func loadRewarded() {
        guard started, rewarded == nil, !loadingRewarded else { return }
        loadingRewarded = true
        RewardedAd.load(with: AdUnits.rewarded, request: Request()) { [weak self] ad, error in
            guard let self else { return }
            loadingRewarded = false
            if let error { adLog.error("Rewarded load failed: \(error.localizedDescription, privacy: .public)") }
            ad?.fullScreenContentDelegate = self
            rewarded = ad
        }
    }

    /// Runs `show` and waits until the ad is dismissed or fails to appear.
    private func present(_ show: () -> Void) async {
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            dismissal = done
            show()
        }
    }

    private func finishPresentation() {
        dismissal?.resume()
        dismissal = nil
    }
}

extension GoogleAds: @preconcurrency FullScreenContentDelegate {
    func adDidDismissFullScreenContent(_ ad: any FullScreenPresentingAd) {
        finishPresentation()
    }

    func ad(_ ad: any FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: any Error) {
        adLog.error("Ad failed to present: \(error.localizedDescription, privacy: .public)")
        finishPresentation()
    }
}

/// No ads: tests, debug screenshot scenes, and players who bought "Reklamsız".
@MainActor
final class NoAds: AdServing {
    var privacyOptionsRequired: Bool { false }
    func start() async {}
    func showInterstitial() async {}
    func showRewarded() async -> Bool { false }
    func presentPrivacyOptions() async {}
}
