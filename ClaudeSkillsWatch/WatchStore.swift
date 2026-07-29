import Foundation
import Observation
import WatchConnectivity
import WatchKit

// MARK: - WatchStore
//
// Owns the watch side of the iPhone link.
//
// Receiving: the iPhone pushes favourites via `updateApplicationContext`, which
// overwrites rather than queues — the watch only ever wants the latest list, and
// it survives the phone being unreachable. The last list is cached to disk so
// the app opens with content instead of a spinner.
//
// Sending: `sendMessage` when the phone is reachable (instant), falling back to
// `transferUserInfo` (queued, guaranteed, survives being out of range). The
// distinction matters to the user, so `SendOutcome` reports which happened.

@MainActor
@Observable
final class WatchStore: NSObject {

    static let shared = WatchStore()

    enum SendOutcome: Equatable {
        case delivered      // phone was awake and took it
        case queued         // will land when the phone is next reachable
        case failed(String)
    }

    private(set) var favorites: [WatchPrompt] = []
    private(set) var isReachable = false
    var lastOutcome: SendOutcome?
    var sendInFlight = false

    private let cacheURL: URL = {
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("watch-favorites.json")
    }()

    private override init() {
        super.init()
        loadCache()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    // MARK: Send

    func send(_ prompt: WatchPrompt) {
        sendInFlight = true
        lastOutcome = nil

        let payload: [String: Any] = [WatchWire.sendPromptKey: prompt.id]
        let session = WCSession.default

        guard session.activationState == .activated else {
            // Localized here rather than at the view: SendOutcome carries a
            // String, and Text(String) skips the string catalogue.
            finish(.failed(String(localized: "Not connected to iPhone")))
            return
        }

        if session.isReachable {
            session.sendMessage(payload, replyHandler: { [weak self] _ in
                Task { @MainActor in self?.finish(.delivered) }
            }, errorHandler: { [weak self] _ in
                // Reachability can lapse between the check and the send; fall
                // back rather than surfacing an error the user can't act on.
                session.transferUserInfo(payload)
                Task { @MainActor in self?.finish(.queued) }
            })
        } else {
            session.transferUserInfo(payload)
            finish(.queued)
        }
    }

    private func finish(_ outcome: SendOutcome) {
        sendInFlight = false
        lastOutcome = outcome
        switch outcome {
        case .delivered: WKInterfaceDevice.current().play(.success)
        case .queued:    WKInterfaceDevice.current().play(.click)
        case .failed:    WKInterfaceDevice.current().play(.failure)
        }
    }

    // MARK: Cache

    private func apply(_ context: [String: Any]) {
        guard let data = context[WatchWire.favoritesKey] as? Data else { return }
        favorites = WatchWire.decode(data)
        try? data.write(to: cacheURL, options: .atomic)
    }

    private func loadCache() {
        guard let data = try? Data(contentsOf: cacheURL) else { return }
        favorites = WatchWire.decode(data)
    }
}

// MARK: - WCSessionDelegate

extension WatchStore: WCSessionDelegate {

    nonisolated func session(_ session: WCSession,
                             activationDidCompleteWith state: WCSessionActivationState,
                             error: Error?) {
        let reachable = session.isReachable
        let context = session.receivedApplicationContext
        Task { @MainActor in
            self.isReachable = reachable
            self.apply(context)
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let reachable = session.isReachable
        Task { @MainActor in self.isReachable = reachable }
    }

    nonisolated func session(_ session: WCSession,
                             didReceiveApplicationContext context: [String: Any]) {
        Task { @MainActor in self.apply(context) }
    }
}
