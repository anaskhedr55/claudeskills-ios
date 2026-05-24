import WidgetKit
import SwiftUI

// MARK: - Widget bundle
//
// IMPORTANT — wiring instructions
//
// This file ships as part of a Widget Extension target you create in
// Xcode (File → New → Target → Widget Extension → "ClaudeSkillsWidget",
// uncheck Live Activity, uncheck Configurable). Drag every file in this
// folder into the new target. Then in Signing & Capabilities:
//   1. Add the App Group capability and select `group.com.claudeskills.app`.
//   2. Make sure the same App Group is enabled on the main app target.
// Also drag these shared files into the widget target's Compile Sources:
//   • ClaudeSkills/Models/Skill.swift
//   • ClaudeSkills/Models/SkillUsage.swift (optional — widget doesn't query SwiftData)
//   • ClaudeSkills/Theme/AppearanceMode.swift  (provides AppGroup.identifier)
//   • ClaudeSkills/Services/AppGroupSnapshot.swift (the SkillSnapshot/AppSnapshot types)
//   • ClaudeSkills/Intents/CopyPromptIntent.swift
//   • ClaudeSkills/Intents/SkillEntity.swift
//   • ClaudeSkills/Services/SkillStore.swift (for entity lookup at intent-perform time)
//   • ClaudeSkills/Services/CuratedFeed.swift (editorsPicks fallback)
// Add the BrandAccent + AccentColor color sets to the widget target's
// Copy Bundle Resources so `Color.brandAccent` resolves.

@main
struct ClaudeSkillsWidgetBundle: WidgetBundle {
    var body: some Widget {
        RecentlyUsedWidget()
        FeaturedSkillWidget()
    }
}
