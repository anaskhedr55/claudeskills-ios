import SwiftUI
import SwiftData
import UIKit

struct SkillDetailView: View {

    let skill: Skill

    @Environment(SkillStore.self)   private var store
    @Environment(StoreManager.self) private var storeManager
    @Environment(\.modelContext) private var modelContext
    @Query private var favorites: [Favorite]
    @Query private var usages: [SkillUsage]

    @State private var copied = false
    @State private var showCopyFallbackAlert = false
    @State private var showPaywall = false

    private var isFavorited: Bool {
        favorites.contains { $0.skillId == skill.id }
    }

    private var isLocked: Bool {
        storeManager.isLocked(skill.id)
    }

    var body: some View {
        scrollContent
            .frame(maxWidth: 800)
            .frame(maxWidth: .infinity)
            .sheet(isPresented: $showPaywall) {
                PaywallView()
                    .environment(storeManager)
                    .presentationDetents([.large])
            }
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

                if isLocked {
                    lockedPromptPlaceholder
                } else {
                    // Prompt
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Prompt", systemImage: "text.quote")
                            .font(.headline)
                            .foregroundStyle(.secondary)

                        Text(skill.prompt)
                            .font(.body)
                            .foregroundStyle(.primary)
                            .textSelection(.enabled)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .compatGlass(in: .rect(cornerRadius: 16))
                    }

                    // Tags
                    if !skill.tags.isEmpty {
                        TagCloud(tags: skill.tags)
                    }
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
            if isLocked {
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
            Text("Claude app wasn't found. The prompt has been copied to your clipboard.")
        }
        .onAppear(perform: recordUsage)
    }

    // MARK: - Locked prompt placeholder

    private var lockedPromptPlaceholder: some View {
        VStack(spacing: 20) {
            Image(systemName: "lock.fill")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(Color.brandAccent)

            VStack(spacing: 6) {
                Text("Premium Prompt")
                    .font(.title3.bold())
                Text("Unlock all 5,500+ prompts with Prompt Mint Premium.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(32)
        .compatGlass(in: .rect(cornerRadius: 20))
        .padding(.horizontal, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Premium prompt. Unlock all 5,500+ prompts with Prompt Mint Premium.")
    }

    // MARK: - Usage tracking

    private func recordUsage() {
        // Register free open (no-op if locked or already premium).
        storeManager.registerOpen(skill.id)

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
    }

    private func openInClaude() {
        guard let encoded = skill.prompt.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "claude://chat?prompt=\(encoded)") else { return }

        if UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
        } else {
            // Fallback: copy prompt and alert user
            UIPasteboard.general.string = skill.prompt
            showCopyFallbackAlert = true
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
// area. Both share `actionPillStyle` so heights match exactly regardless of
// label length, and `.lineLimit(1)` + `.minimumScaleFactor` keep "Open in
// Claude" on one line even at large Dynamic Type sizes. The primary action
// (Open in Claude) is brand-tinted and prominent; the secondary action
// (Copy) is glass with primary tint.

private struct ActionBar: View {
    let copied: Bool
    let onCopy: () -> Void
    let onOpenInClaude: () -> Void

    private let buttonHeight: CGFloat = 52

    var body: some View {
        CompatGlassContainer(spacing: 12) {
            HStack(spacing: 12) {
                Button(action: onCopy) {
                    actionLabel(
                        text: copied ? "Copied!" : "Copy Prompt",
                        systemImage: copied ? "checkmark" : "doc.on.doc"
                    )
                }
                .compatGlassButton()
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
                .compatGlassProminentButton()
                .tint(.brandAccent)
                .controlSize(.large)
                .frame(maxWidth: .infinity, minHeight: buttonHeight)
                .accessibilityLabel("Open in Claude")
                .accessibilityHint("Opens this prompt in the Claude app")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    // `text` must be a LocalizedStringKey, not a String — `Text(String)` skips
    // the string catalogue entirely, which left these two buttons in English on
    // an otherwise fully Arabic screen.
    @ViewBuilder
    private func actionLabel(text: LocalizedStringKey, systemImage: String) -> some View {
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
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Unlock Bar (shown when prompt is locked)

private struct UnlockBar: View {
    let onUnlock: () -> Void

    var body: some View {
        CompatGlassContainer(spacing: 0) {
            Button(action: onUnlock) {
                Label {
                    Text("Unlock All Prompts")
                        .font(.body.weight(.semibold))
                        .lineLimit(1)
                } icon: {
                    Image(systemName: "crown.fill")
                        .font(.body.weight(.semibold))
                }
                .labelStyle(.titleAndIcon)
                .frame(maxWidth: .infinity)
            }
            .compatGlassProminentButton()
            .tint(.brandAccent)
            .controlSize(.large)
            .frame(maxWidth: .infinity, minHeight: 52)
            .accessibilityLabel("Unlock all prompts")
            .accessibilityHint("Opens the upgrade sheet to unlock full access")
        }
        .padding(.horizontal, 16)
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
                        .compatGlassRegular(in: .capsule)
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
