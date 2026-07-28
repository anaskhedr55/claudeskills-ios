import SwiftUI
import SwiftData
import UIKit

struct SkillDetailView: View {

    let skill: Skill

    @Environment(SkillStore.self) private var store
    @Environment(StoreManager.self) private var iap
    @Environment(\.modelContext) private var modelContext
    @Query private var favorites: [Favorite]
    @Query private var usages: [SkillUsage]

    @State private var copied = false
    @State private var showCopyFallbackAlert = false
    @State private var showPaywall = false

    private var isFavorited: Bool {
        favorites.contains { $0.skillId == skill.id }
    }

    /// True when this prompt is behind the paywall for the current user.
    private var locked: Bool { iap.isLocked(skill.id) }

    var body: some View {
        scrollContent
            .frame(maxWidth: 800)
            .frame(maxWidth: .infinity)
    }

    private var scrollContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {

                // Description
                VStack(alignment: .leading, spacing: 8) {
                    Label("About", systemImage: "info.circle")
                        .font(.headline)
                        .foregroundStyle(.secondary)

                    Text(skill.description)
                        .font(.body)
                        .foregroundStyle(.primary)
                }

                Divider()

                // Prompt
                promptSection

                // Tags
                if !skill.tags.isEmpty {
                    TagCloud(tags: skill.tags)
                }
            }
            .padding(16)
        }
        .scrollContentBackground(.hidden)
        .background { BrandBackground() }
        .navigationTitle(skill.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    toggleFavorite()
                } label: {
                    Image(systemName: isFavorited ? "heart.fill" : "heart")
                        .foregroundStyle(isFavorited ? Color(.systemRed) : .primary)
                        .symbolEffect(.bounce, value: isFavorited)
                }
                .accessibilityLabel(isFavorited ? "Remove from favorites" : "Add to favorites")
                .accessibilityHint(isFavorited ? "Removes this skill from your favorites" : "Saves this skill to your favorites tab")
            }
        }
        .safeAreaInset(edge: .bottom) {
            if locked {
                UnlockBar { showPaywall = true }
            } else {
                ActionBar(
                    copied: copied,
                    onCopy: copyPrompt,
                    onOpenInClaude: openInClaude
                )
            }
        }
        .alert("Copied to Clipboard", isPresented: $showCopyFallbackAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("The Claude app wasn't found on this device. The prompt has been copied to your clipboard so you can paste it anywhere.")
        }
        .sheet(isPresented: $showPaywall) {
            PaywallView()
        }
        .onAppear(perform: recordUsage)
    }

    // MARK: - Prompt section (split out so the type-checker stays fast)

    @ViewBuilder
    private var promptSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Prompt", systemImage: "text.quote")
                .font(.headline)
                .foregroundStyle(.secondary)

            if locked {
                lockedPromptCard
            } else {
                unlockedPromptCard
            }
        }
    }

    private var unlockedPromptCard: some View {
        Text(skill.prompt)
            .font(.body)
            .foregroundStyle(.primary)
            .textSelection(.enabled)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(in: .rect(cornerRadius: 16))
    }

    // Locked: the real prompt is blurred behind an overlay and text selection
    // is NOT enabled, so a free user cannot reveal or copy it.
    private var lockedPromptCard: some View {
        Text(skill.prompt)
            .font(.body)
            .foregroundStyle(.primary)
            .lineLimit(8)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(in: .rect(cornerRadius: 16))
            .blur(radius: 8)
            .overlay { LockedPromptOverlay { showPaywall = true } }
            .clipShape(.rect(cornerRadius: 16))
            .accessibilityHidden(true)
    }

    // MARK: - Usage tracking

    private func recordUsage() {
        // Consume a free-tier slot the first time an accessible prompt is
        // opened. No-op for premium users, already-opened prompts, or prompts
        // that are locked (the user can't see those yet).
        if !locked { iap.registerOpen(skill.id) }

        store.recordUsage(
            skill,
            modelContext: modelContext,
            existing: usages.first(where: { $0.skillId == skill.id })
        )
        // Tasteful review prompt after meaningful engagement.
        if let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive })
        {
            ReviewPrompter.registerSkillOpen(in: scene)
        }
    }

    // MARK: - Actions

    private func copyPrompt() {
        store.copyPrompt(skill)
        withAnimation { copied = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation { copied = false }
        }
        registerEngagement()
    }

    private func openInClaude() {
        // Always put the prompt on the clipboard first. This way the user
        // can paste it manually inside Claude if the deep-link auto-fill
        // ever misbehaves, and the prompt is available even if Claude is
        // not installed.
        UIPasteboard.general.string = skill.prompt

        guard let encoded = skill.prompt.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "claude://chat?prompt=\(encoded)") else { return }

        if UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
        } else {
            // Claude isn't installed — surface the alert so the user
            // knows the prompt is on the clipboard and they can install
            // Claude or paste it elsewhere.
            showCopyFallbackAlert = true
        }
        registerEngagement()
    }

    private func registerEngagement() {
        if let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive })
        {
            ReviewPrompter.registerPromptCopy(in: scene)
        }
    }

    private func toggleFavorite() {
        store.toggleFavorite(
            skill,
            modelContext: modelContext,
            existing: favorites.first(where: { $0.skillId == skill.id })
        )
    }
}

// MARK: - Action Bar
//
// Two equal-width pill buttons on a single row, anchored to the bottom safe
// area. The custom HStack-based layout (instead of Label) gives tight
// control over icon + text spacing so "Copy Prompt" and "Open in Claude"
// both fit comfortably on the smallest iPhones and in Arabic, with
// aggressive `minimumScaleFactor` as a final safety net before truncation.

private struct ActionBar: View {
    let copied: Bool
    let onCopy: () -> Void
    let onOpenInClaude: () -> Void

    private let buttonHeight: CGFloat = 52

    var body: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                Button(action: onCopy) {
                    actionLabel(
                        text: copied ? "Copied!" : "Copy Prompt",
                        systemImage: copied ? "checkmark" : "doc.on.doc"
                    )
                }
                .buttonStyle(.glass)
                .tint(copied ? Color(.systemGreen) : .primary)
                .controlSize(.large)
                .frame(maxWidth: .infinity, minHeight: buttonHeight)
                .animation(.easeInOut(duration: 0.2), value: copied)
                .accessibilityLabel(copied ? "Prompt copied to clipboard" : "Copy prompt")
                .accessibilityHint("Copies the full prompt to your clipboard")

                Button(action: onOpenInClaude) {
                    actionLabel(
                        text: "Open in Claude",
                        systemImage: "arrow.up.right.square"
                    )
                }
                .buttonStyle(.glassProminent)
                .tint(.brandAccent)
                .controlSize(.large)
                .frame(maxWidth: .infinity, minHeight: buttonHeight)
                .accessibilityLabel("Open in Claude")
                .accessibilityHint("Opens this prompt in the Claude app")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
    }

    @ViewBuilder
    private func actionLabel(text: LocalizedStringKey, systemImage: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.callout.weight(.semibold))
                .imageScale(.medium)
            Text(text)
                .font(.callout.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .allowsTightening(true)
                .truncationMode(.middle)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 4)
    }
}

// MARK: - Locked prompt overlay
//
// Sits over the blurred prompt body for free users who have used their three
// free prompts. A single tap (anywhere on the overlay or the button) opens the
// paywall.

private struct LockedPromptOverlay: View {
    let onUnlock: () -> Void

    var body: some View {
        Button(action: onUnlock) {
            VStack(spacing: 10) {
                Image(systemName: "lock.fill")
                    .font(.title)
                    .foregroundStyle(Color.brandAccent)
                Text("Premium prompt")
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text("Unlock Premium")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .background(Color.brandAccent, in: .capsule)
            }
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Premium prompt. Unlock Premium to read it.")
    }
}

// MARK: - Unlock bar (bottom CTA for locked prompts)

private struct UnlockBar: View {
    let onUnlock: () -> Void

    var body: some View {
        GlassEffectContainer(spacing: 10) {
            Button(action: onUnlock) {
                HStack(spacing: 8) {
                    Image(systemName: "lock.open.fill")
                        .font(.callout.weight(.semibold))
                    Text("Unlock Premium")
                        .font(.callout.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 4)
            }
            .buttonStyle(.glassProminent)
            .tint(.brandAccent)
            .controlSize(.large)
            .frame(maxWidth: .infinity, minHeight: 52)
            .accessibilityHint("Opens the upgrade options")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
    }
}

// MARK: - Tag Cloud

private struct TagCloud: View {
    let tags: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Tags", systemImage: "tag")
                .font(.headline)
                .foregroundStyle(.secondary)

            FlowLayout(spacing: 8) {
                ForEach(tags, id: \.self) { tag in
                    Text(tag)
                        .font(.caption)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .foregroundStyle(.secondary)
                        .glassEffect(.regular, in: .capsule)
                }
            }
        }
    }
}

// MARK: - Simple Flow Layout

private struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = FlowResult(in: proposal.replacingUnspecifiedDimensions().width, subviews: subviews, spacing: spacing)
        return result.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = FlowResult(in: bounds.width, subviews: subviews, spacing: spacing)
        for (index, frame) in result.frames.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }

    struct FlowResult {
        var frames: [CGRect] = []
        var size: CGSize = .zero

        init(in maxWidth: CGFloat, subviews: Subviews, spacing: CGFloat) {
            var x: CGFloat = 0
            var y: CGFloat = 0
            var lineHeight: CGFloat = 0
            var maxX: CGFloat = 0

            for subview in subviews {
                let size = subview.sizeThatFits(.unspecified)
                if x + size.width > maxWidth, x > 0 {
                    y += lineHeight + spacing
                    x = 0
                    lineHeight = 0
                }
                frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
                lineHeight = max(lineHeight, size.height)
                x += size.width + spacing
                maxX = max(maxX, x - spacing)
            }
            self.size = CGSize(width: maxX, height: y + lineHeight)
        }
    }
}
