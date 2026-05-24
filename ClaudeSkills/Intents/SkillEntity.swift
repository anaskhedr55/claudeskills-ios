import AppIntents

// MARK: - SkillEntity
//
// AppEntity wrapper around `Skill` so it can flow through Shortcuts,
// Spotlight, and AppIntent parameters.

struct SkillEntity: AppEntity, Identifiable {

    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        "Claude Skill"
    }

    static var defaultQuery = SkillEntityQuery()

    let id: String
    let title: String
    let category: String
    let descriptionText: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(title)",
            subtitle: "\(category)"
        )
    }

    init(skill: Skill) {
        self.id = skill.id
        self.title = skill.title
        self.category = skill.category
        self.descriptionText = skill.description
    }
}

// MARK: - Query

struct SkillEntityQuery: EntityQuery {

    func entities(for identifiers: [SkillEntity.ID]) async throws -> [SkillEntity] {
        let store = SkillStore.shared
        return identifiers.compactMap { id in
            store.skill(id: id).map(SkillEntity.init)
        }
    }

    func suggestedEntities() async throws -> [SkillEntity] {
        // Suggest a handful of editorial picks for Shortcuts UI.
        return SkillStore.shared.editorsPicks.prefix(8).map(SkillEntity.init)
    }
}
