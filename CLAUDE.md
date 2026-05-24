# Claude Skills — iOS App

Offline iOS app with 5,500+ ready-to-use prompts ("skills") for Claude AI. Users browse by category, search, copy prompts, open directly in the Claude app, and save favorites.

## Tech Stack

- **Language**: Swift 5.9+
- **UI**: SwiftUI (iOS 17+)
- **Architecture**: MVVM — `@Observable` SkillStore, SwiftUI views, no ViewControllers
- **Persistence**: SwiftData (`Favorite` model only — `skills.json` is read-only bundle resource)
- **Dependencies**: None (zero third-party libraries)
- **Min iOS**: 17

## Project Structure

```
ClaudeSkills/
├── App/
│   ├── ClaudeSkillsApp.swift    # @main entry, modelContainer(for: Favorite.self)
│   └── ContentView.swift        # TabView: Categories | Search | Favorites
├── Models/
│   ├── Skill.swift              # Skill struct + SkillCategory + icon map
│   └── Favorite.swift           # @Model SwiftData class (skillId, addedAt)
├── Services/
│   └── SkillStore.swift         # @Observable — loads JSON, search, category grouping
├── Views/
│   ├── CategoriesView.swift     # 2-col LazyVGrid of CategoryCard
│   ├── CategoryDetailView.swift # List grouped by subcategory + SkillRow
│   ├── SkillDetailView.swift    # Full prompt, Copy/OpenInClaude/Favorite actions
│   ├── SearchView.swift         # .searchable bound to store.searchQuery
│   └── FavoritesView.swift      # @Query favorites, resolved to Skill objects
└── skills.json                  # 5,500+ skills — bundled read-only resource
```

## Data Models

### Skill (Codable struct — from skills.json)
```swift
struct Skill: Identifiable, Codable, Hashable {
    let id: String          // UUID string
    let title: String
    let category: String    // e.g. "Writing", "Coding", "Marketing"
    let subcategory: String // e.g. "Copywriting", "Swift", "SEO"
    let tags: [String]
    let prompt: String      // full prompt text, may contain {placeholders}
    let description: String // one-line summary
    var searchableText: String { /* computed, not encoded */ }
}
```

### Favorite (SwiftData @Model)
```swift
@Model final class Favorite {
    @Attribute(.unique) var skillId: String
    var addedAt: Date
}
```

### SkillCategory (view model)
```swift
struct SkillCategory: Identifiable, Hashable {
    let id: String      // == name
    let name: String
    let systemImage: String
    let count: Int
}
```

## SkillStore (single source of truth)

- `@Observable` — injected as `.environment(store)` from ContentView
- Loads `skills.json` from `Bundle.main` at init
- `skills(in:)` / `skills(in:subcategory:)` — linear filter (fast for 10k)
- `searchQuery` didSet → `applySearch()` → updates `searchResults`
- Search: case-insensitive `.contains` over pre-built `searchableText`
- Categories built in insertion order, each with count

## Key Behaviors

### Copy Prompt
```swift
UIPasteboard.general.string = skill.prompt
UIImpactFeedbackGenerator(style: .medium).impactOccurred()
// shows "Copied!" state for 2 seconds
```

### Open in Claude (deep link)
```swift
let url = URL(string: "claude://chat?prompt=\(encodedPrompt)")
// canOpenURL check → open; fallback: copy + alert
// Requires "claude" in LSApplicationQueriesSchemes in Info.plist
```

### Favorite Toggle
```swift
// Add:    modelContext.insert(Favorite(skillId: skill.id))
// Remove: modelContext.delete(existing)
// UIImpactFeedbackGenerator(style: .light).impactOccurred()
```

## Navigation

TabView (3 tabs) → each wraps a NavigationStack:
- **Categories**: grid → CategoryDetailView → SkillDetailView
- **Search**: searchable list → SkillDetailView
- **Favorites**: list with swipe-to-delete → SkillDetailView

NavigationStack uses typed `.navigationDestination(for:)` for both `SkillCategory` and `Skill`.

## skills.json Format

```json
[
  {
    "id": "uuid-string",
    "title": "Skill Title",
    "category": "Writing",
    "subcategory": "Copywriting",
    "tags": ["tag1", "tag2"],
    "prompt": "Full prompt text with {placeholder} variables...",
    "description": "One-line description of what this skill does."
  }
]
```

**Important**: `skills.json` is bundled at compile time. After editing it, do **Product → Clean Build Folder (⇧⌘K)** then rebuild to see changes in the simulator.

## Current Categories (35+)

Writing, Coding, Marketing, Business, Productivity, Health, Finance, Education, Communication, Career, Sales, Customer Support, Design, Travel, Legal, Research, Social Media, Parenting, Cooking, Relationships, Real Estate, Technology, Science, History, Culture, Language Learning, Sustainability, Music, Film & TV, Personal Development, HR, Entrepreneurship, Email, Product Management, Study, Creative Writing

## Current Status

- ✅ All 5 screens built and wired
- ✅ SwiftData favorites working
- ✅ Copy + haptics + deep link + fallback alert
- ✅ 5,581 skills in skills.json (target: 10,000)
- ⏳ Pending: Info.plist LSApplicationQueriesSchemes entry for "claude"
- ⏳ Pending: App icon, screenshots, App Store listing

## Info.plist Requirements

Add to Info.plist for deep link support:
```xml
<key>LSApplicationQueriesSchemes</key>
<array>
    <string>claude</string>
</array>
```

## Coding Conventions

- Views are pure SwiftUI — no UIKit unless using `UIImpactFeedbackGenerator` or `UIPasteboard`
- `@Environment(SkillStore.self)` to access the store in any view
- `@Environment(\.modelContext)` for SwiftData writes
- `@Query` for reading SwiftData in views
- No force-unwraps; use `guard let` / `if let`
- Mark view subcomponents `private struct` inside the file that owns them
