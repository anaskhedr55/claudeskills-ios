import Foundation
import StoreKit
import SwiftUI

// MARK: - ReviewPrompter
//
// Tasteful "Rate this app" using Apple's native `requestReview`. Triggers
// only after meaningful engagement so the user has something to base the
// rating on. Per Apple's guidelines, the system itself throttles to at
// most 3 prompts per 365 days regardless of how often we call this — we
// add a second layer: at most once per major app version.

enum ReviewPrompter {

    private static let openThreshold  = 20   // Apple 5.6.3: only after substantial engagement
    private static let versionKey    = "lastReviewedAppVersion"
    private static let openCountKey  = "skillOpenCountForReview"
    private static let onboardingKey = AppStorageKey.hasSeenWelcomeV2

    /// Call from `SkillDetailView.onAppear` after `recordUsage()`. Counts
    /// opens, and once the threshold is hit (and the user hasn't been
    /// prompted in this major version), asks the system to show the
    /// native review sheet — which may or may not actually appear, at
    /// Apple's discretion. Never fires during or before onboarding.
    @MainActor
    static func registerSkillOpen(in scene: UIWindowScene?) {
        let defaults = UserDefaults.standard

        // Never prompt before the user has seen and completed onboarding.
        guard defaults.bool(forKey: onboardingKey) else { return }

        let newCount = defaults.integer(forKey: openCountKey) + 1
        defaults.set(newCount, forKey: openCountKey)

        guard newCount >= openThreshold else { return }

        let current = currentMajorVersion()
        let lastPrompted = defaults.string(forKey: versionKey)
        guard lastPrompted != current else { return }

        guard let scene else { return }

        // iOS 16+: prefer the AppStore API.
        if #available(iOS 16.0, *) {
            AppStore.requestReview(in: scene)
        } else {
            SKStoreReviewController.requestReview(in: scene)
        }
        defaults.set(current, forKey: versionKey)
    }

    private static func currentMajorVersion() -> String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        // Bucket by major version only — re-prompt once per 2.x, 3.x, etc.
        let major = v.split(separator: ".").first.map(String.init) ?? v
        return major
    }
}
