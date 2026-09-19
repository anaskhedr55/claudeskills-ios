import Foundation
import AppKit

// MARK: - MacClaudeLauncher
//
// macOS-only launcher for "Open in Claude". Order of preference:
//   1. Open the Claude desktop app via its `claude://` URL scheme if the
//      app is installed (NSWorkspace can resolve the scheme to a handler).
//   2. Try to launch the desktop app by bundle id directly with the
//      prompt placed on the pasteboard so it's ready to paste.
//   3. Fall back to opening Claude in the default browser
//      (https://claude.ai/new with the prompt query parameter).
//
// On iOS the equivalent path lives inside `SkillDetailView.openInClaude()`
// and remains completely untouched.

enum MacClaudeLauncher {

    /// Known bundle IDs for the Claude desktop app. The first match wins.
    private static let knownBundleIDs = [
        "com.anthropic.claudefordesktop",
        "com.anthropic.claude"
    ]

    /// Open a prompt in Claude. Returns the channel actually used so the
    /// UI can show "Opened in Claude" vs "Opened in browser".
    @discardableResult
    static func open(prompt: String) -> Channel {
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        // Query-VALUE encoding: .urlQueryAllowed leaves & + = ? literal,
        // which truncates the prompt at the first ampersand on the receiver.
        let encoded = trimmed.urlQueryValueEncoded ?? ""

        // 1. Try the `claude://` deep link first — only works if the
        //    desktop app is installed and has registered the scheme.
        if let schemeURL = URL(string: "claude://chat?prompt=\(encoded)"),
           NSWorkspace.shared.urlForApplication(toOpen: schemeURL) != nil {
            NSWorkspace.shared.open(schemeURL)
            placeOnPasteboard(prompt)
            return .desktopScheme
        }

        // 2. Try to launch the installed desktop app by bundle id. The
        //    app may not handle our URL but at least the user lands in
        //    Claude with the prompt on the clipboard.
        for bundleID in knownBundleIDs {
            if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
                placeOnPasteboard(prompt)
                let config = NSWorkspace.OpenConfiguration()
                config.activates = true
                NSWorkspace.shared.openApplication(at: appURL, configuration: config) { _, _ in }
                return .desktopBundle
            }
        }

        // 3. Browser fallback — claude.ai in the user's default browser.
        if let webURL = URL(string: "https://claude.ai/new?q=\(encoded)") {
            placeOnPasteboard(prompt)
            NSWorkspace.shared.open(webURL)
            return .browser
        }

        // Last resort — just put the prompt on the pasteboard.
        placeOnPasteboard(prompt)
        return .pasteboardOnly
    }

    private static func placeOnPasteboard(_ text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
    }

    enum Channel {
        case desktopScheme
        case desktopBundle
        case browser
        case pasteboardOnly

        var label: String {
            switch self {
            case .desktopScheme:   return "Opened in Claude"
            case .desktopBundle:   return "Opened Claude (prompt on clipboard)"
            case .browser:         return "Opened claude.ai in your browser"
            case .pasteboardOnly:  return "Prompt copied to clipboard"
            }
        }
    }
}
