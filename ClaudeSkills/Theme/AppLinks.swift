import Foundation

// MARK: - AppLinks
//
// Centralized public URLs for the app. Single source of truth — never
// hardcode URL strings in views. If the org/repo or domain changes, edit
// this file only.

enum AppLinks {

    // Where the public site lives. Swap this to a custom domain once DNS
    // points at the Netlify project (promptmint-990).
    static let baseURL = URL(string: "https://promptmint-990.netlify.app")!

    // MARK: - Public pages

    static var landing:       URL { baseURL }
    static var privacyPolicy: URL { baseURL.appending(path: "privacy.html") }
    static var termsOfUse:    URL { baseURL.appending(path: "terms.html") }
    static var helpCenter:    URL { baseURL }

    // MARK: - App Store

    /// Prompt Mint's Apple ID. One App Store record covers both the iOS and
    /// macOS apps (they share the bundle id `com.ClaudeSkills.app`); value
    /// verified against the live listing via the public lookup API.
    static let appStoreID = "6772636552"

    /// The App Store write-review page. On iOS this universal link opens the
    /// App Store app directly on the rating sheet.
    static var rateApp: URL {
        URL(string: "https://apps.apple.com/app/id\(appStoreID)?action=write-review")!
    }

    /// Same page via the Mac App Store scheme, so macOS opens the store app
    /// rather than a browser tab.
    static var rateAppMacAppStore: URL {
        URL(string: "macappstore://apps.apple.com/app/id\(appStoreID)?action=write-review")!
    }

    // MARK: - Contact + support

    static let supportEmail = "a.m.khder.91@gmail.com"
    static var supportMailto: URL { URL(string: "mailto:\(supportEmail)?subject=Prompt%20Mint%20Support")! }

    /// Support mail pre-filled with store state. A purchase that appears to do
    /// nothing is impossible to diagnose from a user's description alone, so the
    /// body carries the entitlement snapshot with it.
    @MainActor
    static func supportMailto(diagnostics: String) -> URL {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let build   = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        let body = """


        ---
        Prompt Mint \(version) (\(build))
        \(diagnostics)
        """
        var components = URLComponents(string: "mailto:\(supportEmail)")!
        components.queryItems = [
            URLQueryItem(name: "subject", value: "Prompt Mint Support"),
            URLQueryItem(name: "body", value: body),
        ]
        return components.url ?? supportMailto
    }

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

// MARK: - Query-value percent encoding

extension String {
    /// Percent-encodes this string for use as a URL query VALUE.
    ///
    /// `.urlQueryAllowed` describes what may appear in a whole query, so it
    /// leaves `&`, `+`, `=` and `?` literal — and a prompt containing `&`
    /// arrives in Claude truncated at the ampersand, while `+` decodes as a
    /// space. Encoding everything outside the RFC 3986 unreserved set makes
    /// the value delimiter-proof.
    var urlQueryValueEncoded: String? {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return addingPercentEncoding(withAllowedCharacters: allowed)
    }
}
