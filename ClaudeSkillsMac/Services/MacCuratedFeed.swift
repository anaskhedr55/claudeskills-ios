import Foundation

// MARK: - Curated editorial feed (Mac copy)
//
// Mirror of the iOS CuratedFeed editorial extensions, kept in a Mac-only
// file so the iOS source stays untouched. Selection is deterministic per
// week of the year so the rails feel curated and don't reshuffle on every
// launch.

extension SkillStore {

    var macEditorsPicks: [Skill] {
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

    var macTrending: [Skill] {
        let seed = Calendar.current.component(.weekOfYear, from: .now) &+ 13
        var collected: [Skill] = []
        for (offset, cat) in categories.dropFirst(3).prefix(8).map(\.name).enumerated() {
            let candidates = skills.filter { $0.category == cat }
            guard !candidates.isEmpty else { continue }
            let index = (seed &+ offset &+ 7) % candidates.count
            collected.append(candidates[index])
        }
        return Array(collected.prefix(8))
    }

    var macProductivity: [Skill] {
        let buckets = Set(["Business", "Productivity", "Career", "Email"])
        return Array(skills.filter { buckets.contains($0.category) }.prefix(8))
    }

    var macCoding: [Skill] {
        Array(skills.filter { $0.category == "Coding" }.prefix(8))
    }

    var macContentCreation: [Skill] {
        let buckets = Set(["Writing", "Social Media", "Marketing", "Creative Writing"])
        return Array(skills.filter { buckets.contains($0.category) }.prefix(8))
    }
}
