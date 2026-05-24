import Foundation

// MARK: - AppLinks
//
// Centralized public URLs for the app. Single source of truth — never
// hardcode URL strings in views. If the org/repo or domain changes, edit
// this file only.

enum AppLinks {

    // Where the public site lives. Swap this to a custom domain once
    // claudeskills.app DNS points at GitHub Pages.
    static let baseURL = URL(string: "https://anaskhedr55.github.io/claudeskills-ios")!

    // MARK: - Public pages

    static var landing:       URL { baseURL }
    static var privacyPolicy: URL { baseURL.appending(path: "privacy.html") }
    static var termsOfUse:    URL { baseURL.appending(path: "terms.html") }
    static var helpCenter:    URL { baseURL }

    // MARK: - Contact + support

    static let supportEmail = "support@claudeskills.app"
    static var supportMailto: URL { URL(string: "mailto:\(supportEmail)?subject=Claude%20Skills%20Support")! }

    // MARK: - Source / community

    static let githubRepo  = URL(string: "https://github.com/anaskhedr55/claudeskills-ios")!
    static let githubIssues = URL(string: "https://github.com/anaskhedr55/claudeskills-ios/issues")!
    static let releaseNotes = URL(string: "https://github.com/anaskhedr55/claudeskills-ios/releases")!

    // MARK: - Markdown source URLs (alternative views)
    //
    // GitHub natively renders .md files; these are exposed for users who
    // prefer the GitHub-flavored Markdown viewer over the Pages HTML.
    static let privacyPolicyMD = URL(string: "https://github.com/anaskhedr55/claudeskills-ios/blob/main/docs/privacy-policy.md")!
    static let termsOfUseMD    = URL(string: "https://github.com/anaskhedr55/claudeskills-ios/blob/main/docs/terms-of-use.md")!
}
