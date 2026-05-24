import Foundation
import SwiftData
import UIKit

// MARK: - SkillStore helpers
//
// Single source of truth for actions taken on a skill. The context menu,
// SkillDetailView action bar, App Intents, and widgets all flow through
// these so behavior stays consistent and we only have one place to maintain
// haptics, snapshot updates, and side effects.

extension SkillStore {

    /// Copy a skill's prompt to the pasteboard with brand haptics.
    func copyPrompt(_ skill: Skill) {
        UIPasteboard.general.string = skill.prompt
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    /// Toggle the favorite state for a skill. Caller passes in the model
    /// context and the existing record (if any) so this method is testable
    /// without requiring an @Environment.
    func toggleFavorite(_ skill: Skill,
                        modelContext: ModelContext,
                        existing: Favorite?) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        if let existing {
            modelContext.delete(existing)
        } else {
            modelContext.insert(Favorite(skillId: skill.id))
        }
        scheduleSnapshot(modelContext: modelContext)
    }

    /// Record a usage row for the Home → Recent / Continue rails.
    /// Idempotent via in-code uniqueness on `skillId`.
    func recordUsage(_ skill: Skill,
                     modelContext: ModelContext,
                     existing: SkillUsage?) {
        if let existing {
            existing.lastUsedAt = .now
            existing.openCount += 1
        } else {
            modelContext.insert(SkillUsage(skillId: skill.id))
        }
        scheduleSnapshot(modelContext: modelContext)
    }

    /// Capture the current favorites + recents into the App Group snapshot
    /// so widgets see the fresh state. Throttled inside AppGroupSnapshot.
    private func scheduleSnapshot(modelContext: ModelContext) {
        let favIDs = (try? modelContext.fetch(FetchDescriptor<Favorite>()))?.map(\.skillId) ?? []
        let recents = (try? modelContext.fetch(
            FetchDescriptor<SkillUsage>(sortBy: [SortDescriptor(\.lastUsedAt, order: .reverse)])
        ))?.map(\.skillId) ?? []
        Task.detached {
            await AppGroupSnapshot.shared.write(favoriteIDs: favIDs, recentIDs: recents)
        }
    }

    /// One-shot dedupe for both SwiftData models. CloudKit sync can produce
    /// duplicate rows because we can no longer use `@Attribute(.unique)`.
    /// Call once on launch — keeps the oldest Favorite row and the most-
    /// recently-used SkillUsage row per `skillId`.
    func dedupeIfNeeded(modelContext: ModelContext) {
        // Favorites: keep earliest addedAt per skillId
        if let favs = try? modelContext.fetch(FetchDescriptor<Favorite>()) {
            let grouped = Dictionary(grouping: favs, by: \.skillId)
            for (_, rows) in grouped where rows.count > 1 {
                let sorted = rows.sorted { $0.addedAt < $1.addedAt }
                sorted.dropFirst().forEach { modelContext.delete($0) }
            }
        }

        // Usages: keep most-recent lastUsedAt per skillId, sum openCount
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

// MARK: - Curated editorial feed
//
// Derives App-Store-style editorial sections from the bundled skills
// corpus. Selection is deterministic per week so the rails don't reshuffle
// on every launch; week-of-year is used as the seed.

extension SkillStore {

    /// Hand-curated picks. Falls back to the first skill in the top
    /// categories if a featured ID is no longer in `skills.json` after a
    /// data refresh — never empty as long as any skill exists.
    var editorsPicks: [Skill] {
        // Try a small handpicked seed first (titles likely to exist).
        let preferredTitles = [
            "Cold Outreach Email",
            "Refactor Function",
            "OKR Framework",
            "Color Palette Generator",
            "Meeting Request",
            "Brand Voice Guide"
        ]
        var picks: [Skill] = []
        for title in preferredTitles {
            if let match = skills.first(where: { $0.title == title }) {
                picks.append(match)
            }
        }
        if picks.count >= 4 { return Array(picks.prefix(6)) }

        // Fallback: one pick per top category, deterministic per week.
        let seed = Calendar.current.component(.weekOfYear, from: .now)
        let topCats = categories.prefix(6).map(\.name)
        for (offset, cat) in topCats.enumerated() {
            let candidates = skills.filter { $0.category == cat }
            guard !candidates.isEmpty else { continue }
            let index = (seed &+ offset) % candidates.count
            picks.append(candidates[index])
        }
        return Array(picks.prefix(6))
    }

    /// Trending picks — different slice of the same corpus, also stable
    /// for a week so the section feels editorial rather than random.
    var trending: [Skill] {
        let seed = Calendar.current.component(.weekOfYear, from: .now) &+ 13
        var collected: [Skill] = []
        // Take one skill from each of the next-most-popular categories,
        // offset from the seed so Trending ≠ Editor's Picks.
        for (offset, cat) in categories.dropFirst(3).prefix(8).map(\.name).enumerated() {
            let candidates = skills.filter { $0.category == cat }
            guard !candidates.isEmpty else { continue }
            let index = (seed &+ offset &+ 7) % candidates.count
            collected.append(candidates[index])
        }
        return Array(collected.prefix(8))
    }

    /// Productivity-flavored skills — Business + Productivity + Career.
    var productivity: [Skill] {
        let buckets = Set(["Business", "Productivity", "Career", "Email"])
        return Array(skills.filter { buckets.contains($0.category) }.prefix(8))
    }

    /// Coding skills — Coding category + tag filter.
    var coding: [Skill] {
        Array(skills.filter { $0.category == "Coding" }.prefix(8))
    }

    /// Content creation — Writing + Social Media + Marketing.
    var contentCreation: [Skill] {
        let buckets = Set(["Writing", "Social Media", "Marketing", "Creative Writing"])
        return Array(skills.filter { buckets.contains($0.category) }.prefix(8))
    }
}
