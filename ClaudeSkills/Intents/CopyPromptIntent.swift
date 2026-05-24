import AppIntents
import UIKit

// MARK: - CopyPromptIntent
//
// Copies a skill's prompt to the system pasteboard. Used by the widget
// quick-copy button and exposed as a Shortcuts action.

struct CopyPromptIntent: AppIntent {

    static var title: LocalizedStringResource = "Copy Prompt"
    static var description = IntentDescription(
        "Copies the prompt text of a Claude Skill to your clipboard.",
        categoryName: "Skills"
    )

    @Parameter(title: "Skill")
    var skill: SkillEntity

    init() {}

    init(skill: SkillEntity) {
        self.skill = skill
    }

    init(skillID: String) {
        if let skill = SkillStore.shared.skill(id: skillID) {
            self.skill = SkillEntity(skill: skill)
        } else {
            // Fall back to a stub entity so the intent doesn't crash.
            // perform() will no-op if the skill isn't found at runtime.
            self.skill = SkillEntity(skill: Skill(
                id: skillID,
                title: "Unknown",
                category: "—",
                subcategory: "",
                tags: [],
                prompt: "",
                description: ""
            ))
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        guard let real = SkillStore.shared.skill(id: skill.id) else {
            return .result()
        }
        UIPasteboard.general.string = real.prompt
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        return .result()
    }
}
