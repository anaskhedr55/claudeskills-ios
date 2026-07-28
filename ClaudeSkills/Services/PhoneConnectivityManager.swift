import Foundation
import Observation
import UIKit
import UserNotifications
import WatchConnectivity

// MARK: - PhoneConnectivityManager
//
// The iPhone half of the watch link.
//
// Outbound: pushes the favourites list to the watch with
// `updateApplicationContext` — latest-wins, no queue to drain, and it survives
// the watch being asleep.
//
// Inbound: the watch asks for a prompt by id. iOS can wake this app in the
// background to service that, and `UIPasteboard` works there — but launching
// Claude does not, because that needs the foreground. So the prompt lands on the
// clipboard and a local notification invites the user to open it.

@MainActor
@Observable
final class PhoneConnectivityManager: NSObject {

    static let shared = PhoneConnectivityManager()

    /// Set by the app so incoming watch requests can resolve an id to a Skill.
    var skillProvider: (@MainActor (String) -> Skill?)?

    private(set) var isWatchAppInstalled = false

    private override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    // MARK: Outbound — favourites

    /// Mirrors the current favourites to the watch. Cheap to call on every
    /// change: WatchConnectivity coalesces and only the newest context survives.
    func pushFavorites(_ skills: [Skill]) {
        guard WCSession.isSupported(),
              WCSession.default.activationState == .activated else { return }

        let payload = skills.prefix(50).map {
            WatchPrompt(id: $0.id,
                        title: $0.title,
                        category: $0.category,
                        summary: $0.description)
        }
        guard let data = WatchWire.encode(Array(payload)) else { return }
        try? WCSession.default.updateApplicationContext([WatchWire.favoritesKey: data])
    }

    // MARK: Inbound — a prompt sent from the wrist

    private func handleSend(promptID: String) -> Bool {
        guard let skill = skillProvider?(promptID) else { return false }
        UIPasteboard.general.string = skill.prompt
        notify(for: skill)
        return true
    }

    private func notify(for skill: Skill) {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Prompt copied")
        content.body = skill.title
        content.sound = .default
        content.userInfo = ["skillID": skill.id]

        // nil trigger fires immediately, which is what we want — the user just
        // tapped send on their wrist.
        let request = UNNotificationRequest(
            identifier: "watch-send-\(skill.id)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }
}

// MARK: - WCSessionDelegate

extension PhoneConnectivityManager: WCSessionDelegate {

    nonisolated func session(_ session: WCSession,
                             activationDidCompleteWith state: WCSessionActivationState,
                             error: Error?) {
        let installed = session.isWatchAppInstalled
        Task { @MainActor in self.isWatchAppInstalled = installed }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        // Re-activate so a newly paired watch keeps working.
        WCSession.default.activate()
    }

    /// Reachable path — the watch is waiting on a reply.
    nonisolated func session(_ session: WCSession,
                             didReceiveMessage message: [String: Any],
                             replyHandler: @escaping ([String: Any]) -> Void) {
        guard let id = message[WatchWire.sendPromptKey] as? String else {
            replyHandler([WatchWire.acknowledgedKey: false])
            return
        }
        Task { @MainActor in
            let ok = self.handleSend(promptID: id)
            replyHandler([WatchWire.acknowledgedKey: ok])
        }
    }

    /// Queued path — delivered later, nobody is waiting on a reply.
    nonisolated func session(_ session: WCSession,
                             didReceiveUserInfo userInfo: [String: Any]) {
        guard let id = userInfo[WatchWire.sendPromptKey] as? String else { return }
        Task { @MainActor in _ = self.handleSend(promptID: id) }
    }
}
