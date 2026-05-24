import Foundation
import SwiftData

// MARK: - SwiftData usage record

/// Tracks when a skill was last opened. One logical row per skill.
/// Used by Home → Recent and Home → Continue where you left off.
///
/// CloudKit-backed SwiftData containers don't support `@Attribute(.unique)`,
/// so uniqueness on `skillId` is enforced in code via the find-then-update
/// pattern in SkillStore.recordUsage + a launch-time dedupe pass.
@Model
final class SkillUsage {
    var skillId: String = ""
    var lastUsedAt: Date = Date.now
    var openCount: Int = 1

    init(skillId: String, lastUsedAt: Date = .now, openCount: Int = 1) {
        self.skillId = skillId
        self.lastUsedAt = lastUsedAt
        self.openCount = openCount
    }
}
