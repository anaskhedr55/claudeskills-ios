import Foundation
import Observation

// MARK: - SkillStore

@Observable
final class SkillStore {

    /// Shared instance for non-View consumers (App Intents, SpotlightIndexer,
    /// WidgetExtension). Views still receive an env-injected SkillStore so
    /// SwiftUI observation works normally. This shared instance loads the
    /// same `skills.json` and is safe to read concurrently.
    static let shared = SkillStore()

    // All skills, loaded once
    private(set) var skills: [Skill] = []

    // Derived: unique ordered categories with counts
    private(set) var categories: [SkillCategory] = []

    // Search results (empty when query is empty)
    private(set) var searchResults: [Skill] = []

    /// Whether prompt content is rendering in Arabic. Resolved by
    /// `ContentLanguage` from the same App Language picker that drives the UI
    /// language, so the two can never disagree.
    var isArabicContent: Bool { ContentLanguage.isArabic }

    // Search query — setting it triggers a debounced filter
    var searchQuery: String = "" {
        didSet { applySearch() }
    }

    /// Optional category filter applied on top of the text query.
    var searchCategoryFilter: String? = nil {
        didSet { applySearch() }
    }

    // MARK: Init

    init() {
        loadSkills()
    }

    // MARK: Public lookup

    func skill(id: String) -> Skill? {
        skills.first { $0.id == id }
    }

    // MARK: Public API

    /// All skills for a given category name
    func skills(in category: String) -> [Skill] {
        skills.filter { $0.categoryKey == category }
    }

    /// All skills for a given category + subcategory
    func skills(in category: String, subcategory: String) -> [Skill] {
        skills.filter { $0.categoryKey == category && $0.subcategory == subcategory }
    }

    /// Ordered subcategories within a category
    func subcategories(in category: String) -> [String] {
        var seen = Set<String>()
        return skills(in: category)
            .compactMap { skill -> String? in
                let sub = skill.subcategory
                guard !sub.isEmpty, !seen.contains(sub) else { return nil }
                seen.insert(sub)
                return sub
            }
    }

    // MARK: Private

    private func loadSkills() {
        // `skills.json` is bilingual: each record carries both the English text
        // and its Arabic counterpart, and `Skill` picks per `ContentLanguage`.
        //
        // This used to swap in a separate `skills_ar.json` on an Arabic locale.
        // That file was only ever an English duplicate, so the swap served
        // English *and* dropped the Arabic fields — always load the one file.
        guard let url = Bundle.main.url(forResource: "skills", withExtension: "json") else {
            assertionFailure("skills.json not found in bundle")
            return
        }
        do {
            let data = try Data(contentsOf: url)
            let decoded = try JSONDecoder().decode([Skill].self, from: data)
            skills = decoded
            buildCategories()
        } catch {
            assertionFailure("Failed to decode skills.json: \(error)")
        }
    }

    private func buildCategories() {
        var counts: [(name: String, count: Int)] = []
        var seen = Set<String>()

        for skill in skills {
            let cat = skill.categoryKey
            if seen.contains(cat) {
                if let idx = counts.firstIndex(where: { $0.name == cat }) {
                    counts[idx].count += 1
                }
            } else {
                seen.insert(cat)
                counts.append((cat, 1))
            }
        }

        categories = counts.map { item in
            SkillCategory(
                id: item.name,
                name: item.name,
                systemImage: SkillCategory.icon(for: item.name),
                count: item.count
            )
        }
    }

    private func applySearch() {
        let query = searchQuery.lowercased().trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else {
            searchResults = []
            return
        }
        // Linear filter over pre-built searchable strings — fast enough for 10k+
        searchResults = skills.filter { $0.searchableText.contains(query) }
    }
}
