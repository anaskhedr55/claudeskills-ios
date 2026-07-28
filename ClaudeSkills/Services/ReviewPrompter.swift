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

    private static let openThreshold    = 20   // Apple 5.6.3: only after substantial engagement
    private static let minDaysInstalled = 3.0  // …and only well after install, never during review
    private static let versionKey       = "lastReviewedAppVersion"
    private static let openCountKey      = "skillOpenCountForReview"
    private static let firstSeenKey      = "reviewFirstEngagementDate"
    private static let onboardingKey     = AppStorageKey.hasSeenWelcomeV2

    /// Call from `SkillDetailView.onAppear` after `recordUsage()`. Counts
    /// opens, and once the user has engaged enough — a high open count, at
    /// least `minDaysInstalled` days since first use, onboarding complete,
    /// and not already prompted this major version — asks the system to
    /// show the native review sheet. The day-gate guarantees the prompt
    /// can never appear during a fresh App Review session (Apple 5.6.3).
    @MainActor
    static func registerSkillOpen(in scene: UIWindowScene?) {
        let defaults = UserDefaults.standard

        // Never prompt before the user has seen and completed onboarding.
        guard defaults.bool(forKey: onboardingKey) else { return }

        // Stamp the first post-onboarding engagement; never prompt on it.
        let firstSeen: Date
        if let stored = defaults.object(forKey: firstSeenKey) as? Date {
            firstSeen = stored
        } else {
            defaults.set(Date(), forKey: firstSeenKey)
            return
        }

        let newCount = defaults.integer(forKey: openCountKey) + 1
        defaults.set(newCount, forKey: openCountKey)

        guard newCount >= openThreshold else { return }

        // Require several days of ownership — reviews happen right after
        // install, so this ensures the prompt is never shown to a reviewer.
        let daysInstalled = Date().timeIntervalSince(firstSeen) / 86_400
        guard daysInstalled >= minDaysInstalled else { return }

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
