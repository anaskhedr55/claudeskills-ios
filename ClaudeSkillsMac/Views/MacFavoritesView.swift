import SwiftUI
import SwiftData

// MARK: - MacFavoritesView
//
// List of favorited skills with right-click context menu (copy, open in
// Claude, remove). Selecting a row populates the detail column. Deletion
// is via right-click → Remove Favorite or the contextual remove button.

struct MacFavoritesView: View {

    @Binding var selectedSkill: Skill?

    @Environment(SkillStore.self) private var store
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Favorite.addedAt, order: .reverse) private var favorites: [Favorite]

    private var favoriteSkills: [Skill] {
        favorites.compactMap { fav in
            store.skills.first { $0.id == fav.skillId }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            MacPageHeader(
                icon: "heart.fill",
                title: String(localized: "Favorites"),
                subtitle: favoriteSkills.isEmpty
                    ? String(localized: "Tap the heart on any prompt to save it here")
                    : String(localized: "\(favoriteSkills.count) saved · ready to pick up where you left off")
            )

            if favoriteSkills.isEmpty {
                MacFavoritesEmpty()
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(favoriteSkills) { skill in
                            Button {
                                selectedSkill = skill
                            } label: {
                                MacSkillCardRow(
                                    skill: skill,
                                    trailing: AnyView(
                                        Button {
                                            removeFavorite(skill)
                                        } label: {
                                            Image(systemName: "heart.slash")
                                                .foregroundStyle(.secondary)
                                        }
                                        .buttonStyle(.borderless)
                                        .help("Remove from favorites")
                                    )
                                )
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                MacSkillContextMenu(skill: skill,
                                                    onOpen: { selectedSkill = $0 })
                                Divider()
                                Button(role: .destructive) {
                                    removeFavorite(skill)
                                } label: {
                                    Label("Remove Favorite", systemImage: "heart.slash")
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 24)
                    .frame(maxWidth: 820, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .background { MacBrandBackground() }
        .navigationTitle(Text("Favorites"))
        .navigationSubtitle(favoriteSkills.isEmpty ? String(localized: "Nothing saved yet") : String(localized: "\(favoriteSkills.count) saved"))
    }

    private func removeFavorite(_ skill: Skill) {
        if let fav = favorites.first(where: { $0.skillId == skill.id }) {
            modelContext.delete(fav)
        }
    }
}

private struct MacFavoritesEmpty: View {
    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color.brandAccent.opacity(0.14))
                    .frame(width: 84, height: 84)
                Image(systemName: "heart")
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundStyle(.tint)
            }
            .accessibilityHidden(true)

            VStack(spacing: 6) {
                Text("No favorites yet")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.primary)
                Text("Open any prompt from Home or Categories and click the heart\nin the toolbar to save it here.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            Button {
                MacNav.shared.go(.home)
            } label: {
                Label("Browse prompts", systemImage: "square.grid.2x2")
                    .padding(.horizontal, 6)
            }
            .controlSize(.large)
            .tint(.brandAccent)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(40)
    }
}
