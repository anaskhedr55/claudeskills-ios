import Foundation
import StoreKit
import SwiftUI
import UIKit

// MARK: - ReviewPrompter
//
// Tasteful "Rate this app" using Apple's native `requestReview`. Triggers
// only after meaningful engagement so the user has something to base the
// rating on. Per Apple's guidelines, the system itself throttles to at
// most 3 prompts per 365 days regardless of how often we call this — we
// add a second layer: at most once per major app version.

enum ReviewPrompter {

    // Engagement-based trigger: ask after the user's first meaningful
    // action (browse a skill, copy a prompt) OR after a short period of
    // foreground time. Apple's own anti-spam throttle (3 prompts per 365
    // days, system-wide) prevents this from feeling intrusive even at a
    // threshold of 1.
    private static let engagementThreshold = 1

    // Persistence keys — names match the spec from the project owner so
    // they're easy to introspect via `defaults read`.
    private static let versionKey      = "lastReviewedAppVersion"
    private static let engagementKey   = "engagementCount"
    private static let hasRequestedKey = "hasRequestedReviewAfterEngagement"
    private static let lastRequestKey  = "lastReviewRequestDate"
    private static let openCountKey    = "skillOpenCountForReview"  // legacy — kept for migration

    /// App Store ID — used for the "Write a Review" fallback URL from
    /// Settings → Rate App. Update once App Store Connect assigns one.
    private static let appStoreID = "0000000000"

    /// Call from `SkillDetailView.onAppear` after `recordUsage()`.
    /// Opening a skill counts as one engagement.
    @MainActor
    static func registerSkillOpen(in scene: UIWindowScene?) {
        registerEngagement(in: scene)
    }

    /// Call right after `UIPasteboard.general.string = …` for a prompt.
    /// Copying counts as a stronger engagement signal than just opening,
    /// so we register it the same way.
    @MainActor
    static func registerPromptCopy(in scene: UIWindowScene?) {
        registerEngagement(in: scene)
    }

    /// Call from ContentView's onboarding/welcome-completed task after a
    /// few seconds of foreground browsing. This is the "timer" fallback
    /// from the spec: if the user hasn't browsed or copied yet, we still
    /// ask once they've spent a moment in the main app.
    @MainActor
    static func registerActiveBrowsing() {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first(where: { $0.activationState == .foregroundActive })
        registerEngagement(in: scene)
    }

    /// Increments the engagement counter. Once the threshold is met (and
    /// we haven't already prompted in this major version), the native
    /// review sheet is requested with a small delay so it doesn't fight
    /// with the UI transition that caused the engagement (e.g. the
    /// "Copied!" animation).
    @MainActor
    private static func registerEngagement(in scene: UIWindowScene?) {
        let defaults = UserDefaults.standard

        // Bump the counter even after the prompt has been shown — useful
        // for observability and for future heuristics.
        let newCount = defaults.integer(forKey: engagementKey) + 1
        defaults.set(newCount, forKey: engagementKey)

        // Already prompted on this version? Bail.
        if defaults.bool(forKey: hasRequestedKey) {
            let current = currentMajorVersion()
            if defaults.string(forKey: versionKey) == current { return }
        }

        guard newCount >= engagementThreshold else { return }

        // Has this major version already been prompted?
        let current = currentMajorVersion()
        if defaults.string(forKey: versionKey) == current { return }

        guard let scene else { return }

        // Tiny delay so the review sheet doesn't appear mid-animation.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            if #available(iOS 16.0, *) {
                AppStore.requestReview(in: scene)
            } else {
                SKStoreReviewController.requestReview(in: scene)
            }
            defaults.set(current, forKey: versionKey)
            defaults.set(true, forKey: hasRequestedKey)
            defaults.set(Date(), forKey: lastRequestKey)
        }
    }

    /// User-initiated rate request, wired to the "Rate App" Settings row.
    /// Tries the native in-app review sheet first; if iOS throttles it
    /// (or no foreground scene is available), opens the App Store write-
    /// review page so the user always lands somewhere they can rate.
    @MainActor
    static func requestRatingNow() {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first(where: { $0.activationState == .foregroundActive })

        if let scene {
            if #available(iOS 16.0, *) {
                AppStore.requestReview(in: scene)
            } else {
                SKStoreReviewController.requestReview(in: scene)
            }
        }

        // Always offer the fallback — the system sheet is silently
        // throttled and may never appear, so the App Store deep link is
        // the dependable path.
        openWriteReviewPage()
    }

    @MainActor
    private static func openWriteReviewPage() {
        let urlString = "itms-apps://itunes.apple.com/app/id\(appStoreID)?action=write-review"
        guard let url = URL(string: urlString),
              UIApplication.shared.canOpenURL(url) else { return }
        UIApplication.shared.open(url)
    }

    private static func currentMajorVersion() -> String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        // Bucket by major version only — re-prompt once per 2.x, 3.x, etc.
        let major = v.split(separator: ".").first.map(String.init) ?? v
        return major
    }
}
