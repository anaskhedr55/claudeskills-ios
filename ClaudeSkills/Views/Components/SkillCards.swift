import SwiftUI
import SwiftData
import UIKit

// MARK: - Reusable card components
//
// Promoted out of HomeView so the WidgetExtension target can import the same
// view code. Visibility is internal; all cards layer Liquid Glass over the
// host background and use semantic accent + system fonts.

// MARK: - Section header

struct SectionHeader: View {
    let title: String
    var trailing: AnyView? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(LocalizedStringKey(title))
                .font(.title3.weight(.semibold))
                .foregroundStyle(.primary)
                .accessibilityAddTraits(.isHeader)

            Spacer()

            if let trailing { trailing }
        }
    }
}

// MARK: - Continue card

struct ContinueCard: View {
    let skill: Skill

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: SkillCategory.icon(for: skill.category))
                    .font(.headline)
                    .foregroundStyle(.tint)
                Text(skill.category.uppercased())
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .ltrTracking(0.6)
                Spacer()
                Image(systemName: "arrow.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.tint)
            }

            Text(skill.title)
                .font(.title2.weight(.semibold))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
                .lineLimit(2)

            Text(skill.description)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(3)
                .multilineTextAlignment(.leading)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .compatGlass(in: .rect(cornerRadius: 24))
    }
}

// MARK: - Featured card (large hero in a horizontal carousel)

struct FeaturedCard: View {
    let skill: Skill
    var width: CGFloat = 260
    var height: CGFloat = 200

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: SkillCategory.icon(for: skill.category))
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.tint)
                    .frame(width: 36, height: 36)
                    .background(Color.brandAccent.opacity(0.15), in: .circle)

                Spacer()
            }

            Spacer(minLength: 4)

            Text(skill.category.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .ltrTracking(0.5)

            Text(skill.title)
                .font(.headline)
                .foregroundStyle(.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)

            Text(skill.description)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
        .padding(18)
        .frame(width: width, height: height, alignment: .topLeading)
        .compatGlass(in: .rect(cornerRadius: 22))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(skill.category). \(skill.title). \(skill.description)")
    }
}

// MARK: - Compact card (for Recent rows)

struct CompactSkillCard: View {
    let skill: Skill
    var width: CGFloat = 170
    var height: CGFloat = 130

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: SkillCategory.icon(for: skill.category))
                .font(.title3.weight(.semibold))
                .foregroundStyle(.tint)
                .accessibilityHidden(true)

            Spacer(minLength: 0)

            Text(skill.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
        .padding(14)
        .frame(width: width, height: height, alignment: .topLeading)
        .compatGlass(in: .rect(cornerRadius: 18))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(skill.title), in \(skill.category)")
    }
}

// MARK: - Favorite preview card

struct FavoritePreviewCard: View {
    let skill: Skill
    var width: CGFloat = 180
    var height: CGFloat = 140

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "heart.fill")
                    .font(.subheadline)
                    .foregroundStyle(Color(.systemRed))
                Spacer()
                Image(systemName: SkillCategory.icon(for: skill.category))
                    .font(.subheadline)
                    .foregroundStyle(.tint)
            }
            .accessibilityHidden(true)

            Spacer(minLength: 0)

            Text(skill.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)

            Text(skill.category)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(width: width, height: height, alignment: .topLeading)
        .compatGlass(in: .rect(cornerRadius: 18))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Favorite: \(skill.title), in \(skill.category)")
    }
}

// MARK: - Popular category tile

struct PopularCategoryTile: View {
    let category: SkillCategory

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: category.systemImage)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.tint)
                .frame(width: 38, height: 38)
                .background(Color.brandAccent.opacity(0.15), in: .circle)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(LocalizedStringKey(category.name))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text("\(category.count) prompts")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
        .compatGlass(in: .rect(cornerRadius: 18))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(category.name), \(category.count) prompts")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Shared context menu

/// Reusable context menu that drives copy + favorite via the env-injected
/// `SkillStore`. Both the menu and any AppIntent share the same code path
/// through `SkillStore.copyPrompt` / `SkillStore.toggleFavorite`. Includes
/// macOS-friendly Open in Claude and Share actions.
struct SkillContextMenu: View {
    let skill: Skill

    @Environment(SkillStore.self) private var store
    @Environment(StoreManager.self) private var storeManager
    @Environment(\.modelContext) private var modelContext
    @Query private var favorites: [Favorite]

    private var isFavorited: Bool {
        favorites.contains { $0.skillId == skill.id }
    }

    /// The same freemium gate SkillDetailView enforces. A locked skill's
    /// prompt must not leave the app through this menu either — Copy, Open
    /// in Claude and Share all disclose the full prompt text.
    private var isLockedSkill: Bool {
        storeManager.isLocked(skill.id)
    }

    var body: some View {
        if !isLockedSkill {
            Button {
                storeManager.registerOpen(skill.id)
                store.copyPrompt(skill)
                ReviewPrompter.registerUsageEvent()
            } label: {
                Label("Copy Prompt", systemImage: "doc.on.doc")
            }
            .keyboardShortcut("c", modifiers: [.command, .shift])

            Button {
                openInClaude()
            } label: {
                Label("Open in Claude", systemImage: "arrow.up.right.square")
            }
            .keyboardShortcut("o", modifiers: .command)

            Divider()
        }

        Button {
            store.toggleFavorite(
                skill,
                modelContext: modelContext,
                existing: favorites.first(where: { $0.skillId == skill.id })
            )
        } label: {
            Label(isFavorited ? "Remove Favorite" : "Add to Favorites",
                  systemImage: isFavorited ? "heart.slash" : "heart")
        }
        .keyboardShortcut("d", modifiers: .command)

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

    private func openInClaude() {
        // Always copy before opening, so the prompt is ready to paste in
        // Claude without a separate Copy tap. Copying from the menu counts
        // against the free allowance exactly like opening the detail view.
        storeManager.registerOpen(skill.id)
        store.copyPrompt(skill)
        ReviewPrompter.registerUsageEvent()

        guard let encoded = skill.prompt.urlQueryValueEncoded,
              let url = URL(string: "claude://chat?prompt=\(encoded)")
        else { return }
        if UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - Hover modifier

/// Subtle pointer-aware highlight for desktop. No-op on iOS phones because
/// `.onHover` is never triggered there.
struct CardHoverEffect: ViewModifier {
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(hovering ? 1.015 : 1.0)
            .shadow(color: .black.opacity(hovering ? 0.20 : 0), radius: hovering ? 12 : 0, y: hovering ? 6 : 0)
            .animation(.easeOut(duration: 0.18), value: hovering)
            .onHover { hovering = $0 }
            #if targetEnvironment(macCatalyst) || os(macOS)
            .hoverEffect(.highlight)
            #endif
    }
}

extension View {
    /// Apply on desktop-target cards to get a subtle hover lift.
    func cardHover() -> some View {
        modifier(CardHoverEffect())
    }
}
