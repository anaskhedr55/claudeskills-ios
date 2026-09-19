import Foundation
import StoreKit
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// MARK: - ReviewPrompter
//
// One-shot "Rate this app" using Apple's native `requestReview` — never a
// custom popup. The trigger is the user's first successful action on a
// prompt: tapping Copy, or Open in Claude (which also copies). One event,
// one request, ever; the system additionally throttles to 3 prompts per
// 365 days no matter how often this is called.
//
// Open in Claude sends the app to the background before the sheet could
// appear, so the request is kept *pending* and presented on the next
// return to the foreground instead of being burned invisibly.
//
// Compiled into both the iOS and Mac targets.

enum ReviewPrompter {

    private static let askedKey     = "reviewAskedAfterFirstUse"
    private static let pendingKey   = "reviewPendingAfterFirstUse"
    // Written by the retired open-count prompter that shipped in 1.0.x. A
    // user it already prompted must never be prompted a second time.
    private static let legacyVersionKey = "lastReviewedAppVersion"
    private static let onboardingKey    = AppStorageKey.hasSeenWelcomeV2

    /// Delay after a Copy tap so the "Copied!" feedback lands before the
    /// system sheet slides over it.
    private static let postEventDelay: TimeInterval = 1.6

    // MARK: - Launch

    /// Call once from the App initializer. A pending request can outlive
    /// the session that created it (Open in Claude → user never came back),
    /// so the foreground observer must exist before any usage event.
    static func bootstrap() {
        guard activationObserver == nil else { return }
        #if canImport(UIKit)
        let name = UIApplication.didBecomeActiveNotification
        #else
        let name = NSApplication.didBecomeActiveNotification
        #endif
        activationObserver = NotificationCenter.default.addObserver(
            forName: name, object: nil, queue: .main
        ) { _ in
            scheduleAttempt(after: 0.75)
        }
    }

    private static var activationObserver: NSObjectProtocol?

    // MARK: - Events

    /// Call after a successful Copy or Open in Claude. Idempotent: once the
    /// request has been made, every later call returns immediately.
    static func registerUsageEvent() {
        guard isEligible else { return }
        UserDefaults.standard.set(true, forKey: pendingKey)
        scheduleAttempt(after: postEventDelay)
    }

    // MARK: - Presentation

    private static func scheduleAttempt(after seconds: TimeInterval) {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            attemptPresentation()
        }
    }

    @MainActor
    private static func attemptPresentation() {
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: pendingKey), isEligible else { return }

        #if canImport(UIKit)
        // The app is backgrounded mid-open-in-Claude; stay pending until a
        // scene is actually in front, or the sheet can never appear.
        let active = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive }
        guard let scene = active.first(where: { $0.windows.contains(where: \.isKeyWindow) }) ?? active.first
        else { return }
        AppStore.requestReview(in: scene)
        #else
        guard NSApp.isActive else { return }
        SKStoreReviewController.requestReview()
        #endif

        // Calling the API counts as asked whether or not the system chose
        // to display it — that is how Apple designed requestReview.
        defaults.set(true, forKey: askedKey)
        defaults.set(false, forKey: pendingKey)
    }

    // MARK: - Eligibility

    /// True until the one request has been made. Existing installs keep all
    /// their data: the only state this reads is the two review flags plus
    /// the onboarding flag, and an absent flag simply means "not yet".
    private static var isEligible: Bool {
        let defaults = UserDefaults.standard

        // Never prompt before onboarding is complete (Apple 5.6.3 — this
        // also keeps the sheet out of any fresh App Review session).
        guard defaults.bool(forKey: onboardingKey) else { return false }

        guard !defaults.bool(forKey: askedKey) else { return false }

        // Migrate: prompted under the 1.0.x open-count logic → asked.
        if defaults.string(forKey: legacyVersionKey) != nil {
            defaults.set(true, forKey: askedKey)
            defaults.set(false, forKey: pendingKey)
            return false
        }

        return true
    }
}
