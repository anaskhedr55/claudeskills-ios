# ClaudeSkillsWidget — Manual Wiring

These source files belong to a **Widget Extension** target that you create in
Xcode. Editing `project.pbxproj` to add a second target risks corruption, so
the agent leaves that step to you.

## One-time setup in Xcode

1. **Add the target**
   - File → New → Target → iOS → Widget Extension
   - Product Name: `ClaudeSkillsWidget`
   - Uncheck *Include Live Activity*
   - Uncheck *Include Configuration Intent*
   - Embed in `ClaudeSkills`
   - Click Finish.
2. **Replace Xcode's generated files** with the four files in this folder:
   - `ClaudeSkillsWidget.swift` (the `@main` bundle — delete Xcode's placeholder of the same name)
   - `RecentlyUsedWidget.swift`
   - `FeaturedSkillWidget.swift`
   - `ClaudeSkillsWidget.entitlements` (replace the empty one Xcode created)
3. **Add shared sources to the widget target's Compile Sources**
   In the file inspector for each of these files, tick the `ClaudeSkillsWidget`
   target membership checkbox:
   - `ClaudeSkills/Models/Skill.swift`
   - `ClaudeSkills/Theme/AppearanceMode.swift`
   - `ClaudeSkills/Services/AppGroupSnapshot.swift`
   - `ClaudeSkills/Services/SkillStore.swift`
   - `ClaudeSkills/Services/CuratedFeed.swift`
   - `ClaudeSkills/Intents/SkillEntity.swift`
   - `ClaudeSkills/Intents/OpenSkillIntent.swift`
   - `ClaudeSkills/Intents/CopyPromptIntent.swift`
   Also tick `Assets.xcassets` so `Color.brandAccent` resolves in the widget.
4. **Add the App Group capability to BOTH targets**
   Project → Signing & Capabilities → `+ Capability` → *App Groups*.
   - On `ClaudeSkills`: select `group.com.claudeskills.app`
   - On `ClaudeSkillsWidget`: select the same group.
   You must first register `group.com.claudeskills.app` in your Apple Developer
   portal (Identifiers → App Groups → New).
5. **Build & run the widget scheme** at least once so the widget gallery picks it up.

## How it works

The main app writes a slim JSON snapshot of favorites + recents + featured
into the App Group container at `snapshot.json` (`AppGroupSnapshot.write`).
The widget process reads the same file (`AppGroupSnapshot.read`) — there's
no direct SwiftData access from the widget process, which is the most
reliable pattern.

Deep links use the `claudeskills://skill/<id>` scheme. When the user taps a
widget, iOS opens the app at that URL and `ContentView.onOpenURL` routes
through `DeepLinkRouter` to present `SkillDetailView`.

The `Copy` button on the medium Featured widget runs `CopyPromptIntent` via
`Button(intent:)` (iOS 17+ interactive widgets) — no app launch required.
