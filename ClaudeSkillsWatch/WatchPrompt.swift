import Foundation

// MARK: - WatchPrompt
//
// The trimmed shape of a Skill that crosses the WatchConnectivity boundary.
// The watch never needs the full prompt body — it can't copy it and reading it
// on a 45mm screen is unpleasant — so only the identifying fields travel.
// The iPhone resolves `id` back to the real Skill when it receives a send.

struct WatchPrompt: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let category: String
    let summary: String
}

// MARK: - Wire format
//
// WCSession payloads are [String: Any] plists, so both sides agree on these
// keys rather than passing raw Codable blobs around.

enum WatchWire {
    /// iPhone → watch: the current favourites list.
    static let favoritesKey = "favorites"
    /// watch → iPhone: "put this prompt on the clipboard".
    static let sendPromptKey = "sendPromptID"
    /// iPhone → watch: acknowledgement that a send landed.
    static let acknowledgedKey = "acknowledged"

    static func encode(_ prompts: [WatchPrompt]) -> Data? {
        try? JSONEncoder().encode(prompts)
    }

    static func decode(_ data: Data) -> [WatchPrompt] {
        (try? JSONDecoder().decode([WatchPrompt].self, from: data)) ?? []
    }
}
