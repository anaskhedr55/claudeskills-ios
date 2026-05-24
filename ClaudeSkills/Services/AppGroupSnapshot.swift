import Foundation
import WidgetKit

// MARK: - SkillSnapshot (shared model)
//
// Slim representation of a skill that widgets can decode without pulling
// in SwiftData. Lives in App Group container as JSON.

struct SkillSnapshot: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let category: String
    let description: String
    let promptPreview: String   // first ~120 chars for widget preview rendering
}

struct AppSnapshot: Codable {
    var favorites: [SkillSnapshot]
    var recents: [SkillSnapshot]
    var featured: [SkillSnapshot]
    var updatedAt: Date
}

// MARK: - AppGroupSnapshot
//
// Writes a slim JSON snapshot of favorites + recents + featured to the
// App Group container at most every `throttleSeconds`. The widget
// extension reads the same file. Calls `WidgetCenter.reloadAllTimelines()`
// after each successful write.

actor AppGroupSnapshot {

    static let shared = AppGroupSnapshot()

    private init() {}

    private let throttleSeconds: TimeInterval = 3
    private var lastWriteAt: Date = .distantPast

    /// Capture the current favorites/recents and write to disk.
    /// `favorites` and `recents` are arrays of Skill IDs (small enough
    /// to pass cheaply); the snapshot writer resolves them via the
    /// shared SkillStore.
    func write(favoriteIDs: [String], recentIDs: [String], force: Bool = false) async {
        if !force, Date().timeIntervalSince(lastWriteAt) < throttleSeconds {
            return
        }

        let store = SkillStore.shared
        let favs: [SkillSnapshot] = favoriteIDs.compactMap { id in
            store.skill(id: id).map(Self.makeSnapshot)
        }
        let recents: [SkillSnapshot] = recentIDs.prefix(10).compactMap { id in
            store.skill(id: id).map(Self.makeSnapshot)
        }
        let featured: [SkillSnapshot] = store.editorsPicks.prefix(6).map(Self.makeSnapshot)

        let payload = AppSnapshot(
            favorites: favs,
            recents: recents,
            featured: featured,
            updatedAt: .now
        )

        do {
            let data = try JSONEncoder().encode(payload)
            let url = Self.fileURL
            try data.write(to: url, options: Data.WritingOptions.atomic)
            lastWriteAt = .now
            await MainActor.run {
                WidgetCenter.shared.reloadAllTimelines()
            }
        } catch {
            // Non-fatal — widgets just stay on their last snapshot.
        }
    }

    private static func makeSnapshot(_ skill: Skill) -> SkillSnapshot {
        SkillSnapshot(
            id: skill.id,
            title: skill.title,
            category: skill.category,
            description: skill.description,
            promptPreview: String(skill.prompt.prefix(160))
        )
    }

    // MARK: - Path

    /// App-Group-aware URL. If the App Group isn't entitled yet (user
    /// hasn't enabled the capability in Xcode + portal), falls back to
    /// the app's own Documents directory so reads/writes still work in
    /// isolation; widgets just won't be able to read it.
    static var fileURL: URL {
        let filename = "snapshot.json"
        if let containerURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: AppGroup.identifier
        ) {
            return containerURL.appending(path: filename)
        }
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appending(path: filename)
    }

    /// Read for the widget process.
    static func read() -> AppSnapshot? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(AppSnapshot.self, from: data)
    }
}
