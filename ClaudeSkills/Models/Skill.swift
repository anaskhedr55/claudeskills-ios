import Foundation

// MARK: - Skill

struct Skill: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let category: String
    let subcategory: String
    let tags: [String]
    let prompt: String
    let description: String

    // Pre-built search string (lowercased, built once at load time)
    var searchableText: String {
        "\(title) \(category) \(subcategory) \(tags.joined(separator: " ")) \(description) \(prompt)"
            .lowercased()
    }

    enum CodingKeys: String, CodingKey {
        case id, title, category, subcategory, tags, prompt, description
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
