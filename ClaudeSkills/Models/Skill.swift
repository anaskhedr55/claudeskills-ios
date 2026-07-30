import Foundation

// MARK: - Skill

// MARK: - Content language
//
// Resolved once per launch. The App Language picker writes `AppleLanguages`,
// which only takes effect on relaunch, so caching here matches when the rest of
// the app changes language — and it means every `skill.title` in the codebase
// localizes without threading a parameter through 35 call sites.
//
// Deliberately self-contained (literal key, no AppStorageKey dependency) so the
// widget extension can use it too.

enum ContentLanguage {
    private static let defaultsKey = "appLanguage"

    static let isArabic: Bool = {
        switch UserDefaults.standard.string(forKey: defaultsKey) {
        case "ar": return true
        case "en": return false
        default:   return Locale.preferredLanguages.first?.hasPrefix("ar") ?? false
        }
    }()
}

// MARK: - Skill

struct Skill: Identifiable, Codable, Hashable {

    let id: String

    // Stored under the English names; the public accessors below pick a language.
    private let titleEn: String
    private let categoryEn: String
    private let subcategoryEn: String
    private let tagsEn: [String]
    private let promptEn: String
    private let descriptionEn: String

    // Arabic counterparts. Optional because a few records legitimately fall back
    // to English, and because an older bundle predates these keys — a missing
    // value must degrade to English, never to an empty screen.
    let titleAr: String?
    let categoryAr: String?
    let subcategoryAr: String?
    let tagsAr: [String]?
    let promptAr: String?
    let descriptionAr: String?

    // MARK: Language-aware accessors
    //
    // Same names as the old stored properties, so every existing call site keeps
    // working and now respects the language setting.

    var title: String       { ContentLanguage.isArabic ? titleAr.orFallback(titleEn) : titleEn }
    var category: String    { ContentLanguage.isArabic ? categoryAr.orFallback(categoryEn) : categoryEn }
    var subcategory: String { ContentLanguage.isArabic ? subcategoryAr.orFallback(subcategoryEn) : subcategoryEn }
    var prompt: String      { ContentLanguage.isArabic ? promptAr.orFallback(promptEn) : promptEn }
    var description: String { ContentLanguage.isArabic ? descriptionAr.orFallback(descriptionEn) : descriptionEn }

    var tags: [String] {
        guard ContentLanguage.isArabic, let tagsAr, !tagsAr.isEmpty else { return tagsEn }
        return tagsAr
    }

    /// The English category, regardless of language — grouping, icon lookup and
    /// `skills(in:)` all key off this, so it must stay stable when the UI flips.
    var categoryKey: String { categoryEn }

    /// Both languages are always indexed, so a query typed in either one finds
    /// the prompt no matter which language the UI is showing.
    var searchableText: String {
        let en = "\(titleEn) \(categoryEn) \(subcategoryEn) \(tagsEn.joined(separator: " ")) \(descriptionEn) \(promptEn)"
        let ar = [titleAr, categoryAr, subcategoryAr, descriptionAr, promptAr]
            .compactMap { $0 }
            .joined(separator: " ")
        return "\(en) \(ar) \((tagsAr ?? []).joined(separator: " "))".lowercased()
    }

    /// Explicit init because the storage is renamed for the Codable mapping —
    /// callers still speak English field names, and Arabic is optional so stubs
    /// and previews stay short.
    init(
        id: String,
        title: String,
        category: String,
        subcategory: String,
        tags: [String],
        prompt: String,
        description: String,
        titleAr: String? = nil,
        categoryAr: String? = nil,
        subcategoryAr: String? = nil,
        tagsAr: [String]? = nil,
        promptAr: String? = nil,
        descriptionAr: String? = nil
    ) {
        self.id = id
        self.titleEn = title
        self.categoryEn = category
        self.subcategoryEn = subcategory
        self.tagsEn = tags
        self.promptEn = prompt
        self.descriptionEn = description
        self.titleAr = titleAr
        self.categoryAr = categoryAr
        self.subcategoryAr = subcategoryAr
        self.tagsAr = tagsAr
        self.promptAr = promptAr
        self.descriptionAr = descriptionAr
    }

    enum CodingKeys: String, CodingKey {
        case id
        case titleEn = "title"
        case categoryEn = "category"
        case subcategoryEn = "subcategory"
        case tagsEn = "tags"
        case promptEn = "prompt"
        case descriptionEn = "description"
        case titleAr, categoryAr, subcategoryAr, tagsAr, promptAr, descriptionAr
    }
}

private extension Optional where Wrapped == String {
    /// Empty strings are as useless as nil here, so both fall back.
    func orFallback(_ fallback: String) -> String {
        guard let self, !self.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return fallback
        }
        return self
    }
}

// MARK: - Category

struct SkillCategory: Identifiable, Hashable {
    let id: String          // same as name, used as stable identity
    let name: String
    let systemImage: String
    let count: Int
}

// MARK: - Category metadata

extension SkillCategory {
    /// Canonical icon mapping — add new categories here
    static let iconMap: [String: String] = [
        "Writing":     "pencil.and.outline",
        "Coding":      "chevron.left.forwardslash.chevron.right",
        "Marketing":   "megaphone",
        "Email":       "envelope",
        "Study":       "book",
        "Business":    "briefcase",
        "Design":      "paintbrush",
        "Career":      "person.badge.plus",
        "Health":      "heart",
        "Travel":      "airplane",
        "Finance":     "dollarsign.circle",
        "Legal":       "building.columns",
        "Productivity":"checklist",
        "Social Media":"bubble.left.and.bubble.right",
        "Sales":       "chart.line.uptrend.xyaxis",
        "Education":   "graduationcap",
        "Customer Support": "headphones",
        "Research":    "magnifyingglass",
        "Cooking":     "fork.knife",
        "Parenting":   "figure.2.and.child.holdinghands"
    ]

    static func icon(for name: String) -> String {
        iconMap[name] ?? "square.grid.2x2"
    }
}
