import Foundation
import SwiftData
import AppKit

// MARK: - Mac-only SkillStore actions
//
// Mirror of iOS CuratedFeed actions but using NSPasteboard. Kept here so
// iOS files stay untouched and Mac has its own action layer.

extension SkillStore {

    /// Copy a skill's prompt to the macOS pasteboard.
    func copyPromptMac(_ skill: Skill) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(skill.prompt, forType: .string)
    }

    /// Toggle the favorite state. Mac mirror of the iOS toggleFavorite.
    func toggleFavoriteMac(_ skill: Skill,
                           modelContext: ModelContext,
                           existing: Favorite?) {
        if let existing {
            modelContext.delete(existing)
        } else {
            modelContext.insert(Favorite(skillId: skill.id))
        }
    }

    /// Record a usage row for "Recent" / "Continue where you left off".
    func recordUsageMac(_ skill: Skill,
                        modelContext: ModelContext,
                        existing: SkillUsage?) {
        if let existing {
            existing.lastUsedAt = .now
            existing.openCount += 1
        } else {
            modelContext.insert(SkillUsage(skillId: skill.id))
        }
    }

    /// One-shot dedupe pass for the Mac launch — Favorite and SkillUsage
    /// can both have duplicates because CloudKit-backed SwiftData stores
    /// don't support `@Attribute(.unique)`.
    func dedupeIfNeededMac(modelContext: ModelContext) {
        if let favs = try? modelContext.fetch(FetchDescriptor<Favorite>()) {
            let grouped = Dictionary(grouping: favs, by: \.skillId)
            for (_, rows) in grouped where rows.count > 1 {
                let sorted = rows.sorted { $0.addedAt < $1.addedAt }
                sorted.dropFirst().forEach { modelContext.delete($0) }
            }
        }

        if let usages = try? modelContext.fetch(FetchDescriptor<SkillUsage>()) {
            let grouped = Dictionary(grouping: usages, by: \.skillId)
            for (_, rows) in grouped where rows.count > 1 {
                let sorted = rows.sorted { $0.lastUsedAt > $1.lastUsedAt }
                let keeper = sorted.first!
                keeper.openCount = rows.reduce(0) { $0 + $1.openCount }
                sorted.dropFirst().forEach { modelContext.delete($0) }
            }
        }

        try? modelContext.save()
    }
}
