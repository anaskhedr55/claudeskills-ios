import SwiftUI
import SwiftData
import AppKit

// MARK: - MacSkillDetailView
//
// Detail column for the selected skill. Title bar + toolbar buttons
// (Copy, Open in Claude, Favorite). The prompt is shown in a selectable
// monospaced container so users can pull individual fragments.
//
// "Open in Claude" routes through MacClaudeLauncher, which tries the
// desktop URL scheme first, then the desktop bundle id, then falls back
// to https://claude.ai/new in the default browser.

struct MacSkillDetailView: View {

    let skill: Skill

    @Environment(SkillStore.self) private var store
    @Environment(StoreManager.self) private var iap
    @Environment(\.modelContext) private var modelContext
    @Query private var favorites: [Favorite]
    @Query private var usages: [SkillUsage]

    @State private var copied = false
    @State private var openStatus: MacClaudeLauncher.Channel?
    @State private var showPaywall = false

    private var isFavorited: Bool {
        favorites.contains { $0.skillId == skill.id }
    }

    /// True when this prompt is behind the paywall for this user.
    private var locked: Bool { iap.isLocked(skill.id) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {

                header

                Divider()

                // About
                section(title: "About", systemImage: "info.circle") {
                    Text(skill.description)
                        .font(.body)
                        .foregroundStyle(.primary)
                        .textSelection(.enabled)
                }

                // Prompt
                section(title: "Prompt", systemImage: "text.quote") {
                    promptBody
                }

                // Tags
                if !skill.tags.isEmpty {
                    section(title: "Tags", systemImage: "tag") {
                        MacTagCloud(tags: skill.tags)
                    }
                }

                if let status = openStatus {
                    Label(status.label, systemImage: "arrow.up.right.square")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                        .transition(.opacity)
                }

                // Bottom breathing room so the bottom action bar doesn't
                // visually clip the last paragraph of the prompt.
                Color.clear.frame(height: 16)
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 8)
            .frame(maxWidth: 820, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background { MacBrandBackground() }
        .navigationTitle(skill.title)
        .navigationSubtitle(skill.category)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    toggleFavorite()
                } label: {
                    Image(systemName: isFavorited ? "heart.fill" : "heart")
                        .foregroundStyle(isFavorited ? Color.brandAccent : .primary)
                        .symbolRenderingMode(.hierarchical)
                }
                .help(isFavorited ? "Remove from favorites (⌘D)" : "Add to favorites (⌘D)")
                .keyboardShortcut("d", modifiers: .command)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if locked {
                MacUnlockBar { showPaywall = true }
            } else {
                MacSkillActionBar(
                    copied: copied,
                    onCopy: copyPrompt,
                    onOpenInClaude: openInClaude
                )
            }
        }
        .sheet(isPresented: $showPaywall) {
            MacPaywallView()
                .environment(iap)
        }
        .onAppear(perform: onAppearGate)
    }

    // MARK: - Prompt body (gated)

    @ViewBuilder
    private var promptBody: some View {
        if locked {
            lockedPrompt
        } else {
            unlockedPrompt
        }
    }

    private var unlockedPrompt: some View {
        Text(skill.prompt)
            .font(.system(.body, design: .default))
            .foregroundStyle(.primary)
            .textSelection(.enabled)
            .multilineTextAlignment(.leading)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.regularMaterial, in: .rect(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.secondary.opacity(0.12))
            )
    }

    private var lockedPrompt: some View {
        Text(skill.prompt)
            .font(.system(.body, design: .default))
            .foregroundStyle(.primary)
            .textSelection(.disabled)
            .multilineTextAlignment(.leading)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.regularMaterial, in: .rect(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.secondary.opacity(0.12))
            )
            .blur(radius: 8)
            .overlay { lockOverlay }
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Premium prompt. Unlock to view.")
    }

    private var lockOverlay: some View {
        VStack(spacing: 12) {
            Image(systemName: "lock.fill")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(Color.brandAccent)

            Text("Premium prompt")
                .font(.headline)
                .foregroundStyle(.primary)

            Text("You've used all 3 free prompts. Unlock the full library to view this one.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)

            Button {
                showPaywall = true
            } label: {
                Label("Unlock Premium", systemImage: "crown.fill")
                    .font(.body.weight(.semibold))
                    .padding(.horizontal, 8)
            }
            .controlSize(.large)
            .buttonStyle(.borderedProminent)
            .tint(.brandAccent)
            .padding(.top, 2)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 12))
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(Color.brandAccent.opacity(0.18))
                        .frame(width: 44, height: 44)
                    Image(systemName: SkillCategory.icon(for: skill.category))
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.tint)
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(skill.title)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                    Text(skill.category + (skill.subcategory.isEmpty ? "" : " · \(skill.subcategory)"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }
        }
    }

    // MARK: - Section helper

    @ViewBuilder
    private func section<Content: View>(title: String,
                                        systemImage: String,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: systemImage)
                .font(.headline)
                .foregroundStyle(.secondary)
            content()
        }
    }

    // MARK: - Actions

    /// On appear: if the prompt is unlocked, consume a free slot (registerOpen
    /// is a no-op for premium users / already-opened prompts) and record usage
    /// for "Recent". If it's locked, do neither — the user must unlock first.
    private func onAppearGate() {
        guard !locked else { return }
        iap.registerOpen(skill.id)
        recordUsage()
    }

    private func recordUsage() {
        store.recordUsageMac(
            skill,
            modelContext: modelContext,
            existing: usages.first(where: { $0.skillId == skill.id })
        )
    }

    private func copyPrompt() {
        store.copyPromptMac(skill)
        withAnimation { copied = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation { copied = false }
        }
        ReviewPrompter.registerUsageEvent()
    }

    private func openInClaude() {
        // MacClaudeLauncher copies the prompt on every channel, so this
        // counts as a successful copy for the review prompt too.
        let channel = MacClaudeLauncher.open(prompt: skill.prompt)
        ReviewPrompter.registerUsageEvent()
        withAnimation { openStatus = channel }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            withAnimation { openStatus = nil }
        }
    }

    private func toggleFavorite() {
        store.toggleFavoriteMac(
            skill,
            modelContext: modelContext,
            existing: favorites.first(where: { $0.skillId == skill.id })
        )
    }

}

// MARK: - Bottom action bar
//
// Matches the iOS ActionBar in SkillDetailView: two equal-width 52pt pill
// buttons side by side. Copy Prompt (glass / secondary) on the left,
// Open in Claude (brand-orange filled / primary) on the right. Both
// labels are TEXT + ICON. Copy transitions to "Copied!" with a checkmark
// for ~2 seconds, matching iOS behavior.

private struct MacSkillActionBar: View {

    let copied: Bool
    let onCopy: () -> Void
    let onOpenInClaude: () -> Void

    @State private var copyHover = false
    @State private var openHover = false

    private let buttonHeight: CGFloat = 52
    private let cornerRadius: CGFloat = 14

    var body: some View {
        VStack(spacing: 0) {
            Divider().opacity(0.6)

            HStack(spacing: 12) {
                // Copy Prompt — glass pill
                Button(action: onCopy) {
                    actionLabel(
                        text: copied ? "Copied!" : "Copy Prompt",
                        systemImage: copied ? "checkmark" : "doc.on.doc",
                        tint: copied ? Color.green : .primary
                    )
                    .frame(maxWidth: .infinity, minHeight: buttonHeight)
                    .background(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(.regularMaterial)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .stroke(copyHover ? Color.primary.opacity(0.25) : Color.secondary.opacity(0.18),
                                    lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(copyHover ? 0.10 : 0), radius: copyHover ? 6 : 0, y: 2)
                    .animation(.easeOut(duration: 0.15), value: copyHover)
                    .animation(.easeInOut(duration: 0.2), value: copied)
                    .contentShape(RoundedRectangle(cornerRadius: cornerRadius))
                }
                .buttonStyle(.plain)
                .onHover { copyHover = $0 }
                .help("Copy prompt (⇧⌘C)")
                .keyboardShortcut("c", modifiers: [.command, .shift])
                .accessibilityLabel(copied ? "Prompt copied to clipboard" : "Copy prompt")

                // Open in Claude — brand-orange filled pill (primary)
                Button(action: onOpenInClaude) {
                    actionLabel(
                        text: "Open in Claude",
                        systemImage: "arrow.up.right.square",
                        tint: .white
                    )
                    .frame(maxWidth: .infinity, minHeight: buttonHeight)
                    .background(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.brandAccent,
                                        Color.brandAccent.opacity(openHover ? 0.85 : 0.92)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .stroke(Color.white.opacity(0.18), lineWidth: 1)
                    )
                    .shadow(color: Color.brandAccent.opacity(openHover ? 0.45 : 0.28),
                            radius: openHover ? 10 : 6, y: 3)
                    .animation(.easeOut(duration: 0.15), value: openHover)
                    .contentShape(RoundedRectangle(cornerRadius: cornerRadius))
                }
                .buttonStyle(.plain)
                .onHover { openHover = $0 }
                .help("Open in Claude (⌘O)")
                .keyboardShortcut("o", modifiers: .command)
                .accessibilityLabel("Open in Claude")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(.thinMaterial)
    }

    @ViewBuilder
    private func actionLabel(text: String, systemImage: String, tint: Color) -> some View {
        Label {
            Text(text)
                .font(.body.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
        }
        .labelStyle(.titleAndIcon)
        .foregroundStyle(tint)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Unlock bar (locked state)
//
// Replaces the Copy / Open action bar when the prompt is paywalled. A single
// full-width brand-orange "Unlock Premium" pill that opens the paywall sheet.

private struct MacUnlockBar: View {

    let onUnlock: () -> Void

    @State private var hovering = false

    private let buttonHeight: CGFloat = 52
    private let cornerRadius: CGFloat = 14

    var body: some View {
        VStack(spacing: 0) {
            Divider().opacity(0.6)

            Button(action: onUnlock) {
                Label {
                    Text("Unlock Premium")
                        .font(.body.weight(.semibold))
                        .lineLimit(1)
                } icon: {
                    Image(systemName: "crown.fill")
                        .font(.body.weight(.semibold))
                }
                .labelStyle(.titleAndIcon)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: buttonHeight)
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.brandAccent,
                                    Color.brandAccent.opacity(hovering ? 0.85 : 0.92)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(Color.white.opacity(0.18), lineWidth: 1)
                )
                .shadow(color: Color.brandAccent.opacity(hovering ? 0.45 : 0.28),
                        radius: hovering ? 10 : 6, y: 3)
                .animation(.easeOut(duration: 0.15), value: hovering)
                .contentShape(RoundedRectangle(cornerRadius: cornerRadius))
            }
            .buttonStyle(.plain)
            .onHover { hovering = $0 }
            .help("Unlock the full prompt library")
            .accessibilityLabel("Unlock Premium")
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(.thinMaterial)
    }
}

// MARK: - Tag cloud (Mac)

private struct MacTagCloud: View {
    let tags: [String]

    private let columns = [GridItem(.adaptive(minimum: 80), spacing: 8)]

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
            ForEach(tags, id: \.self) { tag in
                Text(tag)
                    .font(.caption)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .foregroundStyle(.secondary)
                    .background(.regularMaterial, in: .capsule)
                    .overlay(Capsule().stroke(Color.secondary.opacity(0.15)))
            }
        }
    }
}

// MARK: - Shared context menu for Mac cards/rows

struct MacSkillContextMenu: View {

    let skill: Skill
    let onOpen: (Skill) -> Void

    @Environment(SkillStore.self) private var store
    @Environment(StoreManager.self) private var iap
    @Environment(\.modelContext) private var modelContext
    @Query private var favorites: [Favorite]

    private var isFavorited: Bool {
        favorites.contains { $0.skillId == skill.id }
    }

    /// The same freemium gate MacSkillDetailView enforces. A locked skill's
    /// prompt must not leave the app through this menu either — Copy, Open
    /// in Claude and Share all disclose the full prompt text. "Open" stays
    /// available because the detail view gates itself.
    private var isLockedSkill: Bool {
        iap.isLocked(skill.id)
    }

    var body: some View {
        Button {
            onOpen(skill)
        } label: {
            Label("Open", systemImage: "doc.text")
        }

        if !isLockedSkill {
            Button {
                iap.registerOpen(skill.id)
                store.copyPromptMac(skill)
                ReviewPrompter.registerUsageEvent()
            } label: {
                Label("Copy Prompt", systemImage: "doc.on.doc")
            }

            Button {
                iap.registerOpen(skill.id)
                MacClaudeLauncher.open(prompt: skill.prompt)
                ReviewPrompter.registerUsageEvent()
            } label: {
                Label("Open in Claude", systemImage: "arrow.up.right.square")
            }
        }

        Divider()

        Button {
            store.toggleFavoriteMac(
                skill,
                modelContext: modelContext,
                existing: favorites.first(where: { $0.skillId == skill.id })
            )
        } label: {
            Label(isFavorited ? "Remove Favorite" : "Add to Favorites",
                  systemImage: isFavorited ? "heart.slash" : "heart")
        }

        if !isLockedSkill {
            Divider()

            ShareLink(item: shareText, subject: Text(skill.title)) {
                Label("Share…", systemImage: "square.and.arrow.up")
            }
        }
    }

    private var shareText: String {
        "\(skill.title)\n\n\(skill.description)\n\n\(skill.prompt)"
    }
}
