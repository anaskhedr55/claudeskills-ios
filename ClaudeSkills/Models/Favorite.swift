import Foundation
import SwiftData

// MARK: - SwiftData Favorite model

// CloudKit-backed SwiftData containers don't support `@Attribute(.unique)`.
// Uniqueness on `skillId` is enforced in code via the find-then-update
// pattern in SkillStore.toggleFavorite + a launch-time dedupe pass in
// SkillStore.dedupeFavorites().
@Model
final class Favorite {
    var skillId: String = ""
    var addedAt: Date = Date.now

    init(skillId: String, addedAt: Date = .now) {
        self.skillId = skillId
        self.addedAt = addedAt
    }
}
