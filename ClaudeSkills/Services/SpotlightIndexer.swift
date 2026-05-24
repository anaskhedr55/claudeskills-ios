import Foundation
import CoreSpotlight
import UniformTypeIdentifiers

// MARK: - SpotlightIndexer
//
// Indexes skills into iOS Spotlight so users can search across the corpus
// from outside the app. Three domains so we can refresh a slice cheaply:
// `favorites`, `recents`, `all`. Full-corpus indexing runs once per
// install (gated by `didIndexFullCorpus`), in batches of 200, off the
// main thread.

actor SpotlightIndexer {

    static let shared = SpotlightIndexer()

    private init() {}

    // MARK: - Domain identifiers

    enum Domain: String {
        case favorites
        case recents
        case all
    }

    // MARK: - Entry point

    /// Called at app launch with the current favorite + recent skill IDs.
    /// Re-indexes the favorites + recents slices synchronously (fast —
    /// dozens of items at most), then kicks off the full-corpus pass in
    /// the background on first launch only.
    func reindexHotSlices(favoriteIDs: [String],
                          recentIDs: [String]) async {
        let store = SkillStore.shared
        let favs = favoriteIDs.compactMap { store.skill(id: $0) }
        let recents = recentIDs.compactMap { store.skill(id: $0) }

        await reindex(skills: favs, in: .favorites)
        await reindex(skills: recents, in: .recents)

        let didFull = UserDefaults.standard.bool(forKey: AppStorageKey.didIndexFullCorpus)
        if !didFull {
            Task.detached(priority: .background) { [weak self] in
                await self?.indexFullCorpus(store.skills)
                UserDefaults.standard.set(true, forKey: AppStorageKey.didIndexFullCorpus)
            }
        }
    }

    // MARK: - Index full corpus

    private func indexFullCorpus(_ skills: [Skill]) async {
        // Chunked to avoid CSIndexErrorDomain quota throttling.
        let chunkSize = 200
        var index = 0
        while index < skills.count {
            let end = min(index + chunkSize, skills.count)
            let chunk = Array(skills[index..<end])
            await reindex(skills: chunk, in: .all, deletePrior: index == 0)
            index = end
        }
    }

    // MARK: - Reindex a domain

    func reindex(skills: [Skill],
                 in domain: Domain,
                 deletePrior: Bool = true) async {
        guard !skills.isEmpty || deletePrior else { return }

        if deletePrior {
            do {
                try await CSSearchableIndex.default()
                    .deleteSearchableItems(withDomainIdentifiers: [domain.rawValue])
            } catch {
                // Non-fatal — proceed to re-add anyway.
            }
        }

        let items = skills.map { skill in
            let attrs = CSSearchableItemAttributeSet(itemContentType: UTType.text.identifier)
            attrs.title = skill.title
            attrs.contentDescription = "\(skill.category) · \(skill.description)"
            attrs.keywords = skill.tags + [skill.category, skill.subcategory]
            attrs.actionIdentifiers = ["OpenSkillIntent"]
            return CSSearchableItem(
                uniqueIdentifier: skill.id,
                domainIdentifier: domain.rawValue,
                attributeSet: attrs
            )
        }

        do {
            try await CSSearchableIndex.default().indexSearchableItems(items)
        } catch {
            // Don't crash if Spotlight throttles or is disabled.
        }
    }

    // MARK: - Drop everything

    func reset() async {
        try? await CSSearchableIndex.default().deleteAllSearchableItems()
        UserDefaults.standard.set(false, forKey: AppStorageKey.didIndexFullCorpus)
    }
}
