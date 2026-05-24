import AppIntents
import SwiftUI

// MARK: - OpenSkillIntent
//
// Foregrounds the app and navigates to the given skill. Bound to
// Spotlight results via CSSearchableItemAttributeSet.actionIdentifiers
// and surfaced as a Shortcuts action.

struct OpenSkillIntent: AppIntent {

    static var title: LocalizedStringResource = "Open Skill"
    static var description = IntentDescription(
        "Opens a Claude Skill prompt in Claude Skills.",
        categoryName: "Skills"
    )

    static var openAppWhenRun: Bool = true

    @Parameter(title: "Skill")
    var skill: SkillEntity

    init() {}

    init(skill: SkillEntity) {
        self.skill = skill
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        DeepLinkRouter.shared.requestOpen(skillID: skill.id)
        return .result()
    }
}

// MARK: - DeepLinkRouter
//
// Tiny mailbox shared between the App Intent, the widget URL handler, and
// ContentView's `.onChange` observer. The view layer pulls the request
// and pushes the SkillDetailView; the router clears itself after.

@MainActor
final class DeepLinkRouter: ObservableObject {

    static let shared = DeepLinkRouter()

    @Published var pendingSkillID: String?

    private init() {}

    func requestOpen(skillID: String) {
        pendingSkillID = skillID
    }

    func consume() -> String? {
        let id = pendingSkillID
        pendingSkillID = nil
        return id
    }
}
