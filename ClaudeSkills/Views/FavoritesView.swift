import SwiftUI
import SwiftData

struct FavoritesView: View {

    @Environment(SkillStore.self) private var store
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Favorite.addedAt, order: .reverse) private var favorites: [Favorite]

    /// Resolve persisted skill IDs back to full Skill objects
    private var favoriteSkills: [Skill] {
        favorites.compactMap { fav in
            store.skills.first { $0.id == fav.skillId }
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if favoriteSkills.isEmpty {
                    FavoritesEmptyState()
                } else {
                    List {
                        ForEach(favoriteSkills) { skill in
                            NavigationLink(value: skill) {
                                SkillRow(skill: skill)
                            }
                        }
                        .onDelete(perform: delete)
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .frame(maxWidth: 800)
                    .frame(maxWidth: .infinity)
                }
            }
            .background { BrandBackground() }
            .navigationTitle("Favorites")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                if !favoriteSkills.isEmpty {
                    EditButton()
                }
            }
            .navigationDestination(for: Skill.self) { skill in
                SkillDetailView(skill: skill)
            }
        }
    }

    // MARK: - Delete

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            let skill = favoriteSkills[index]
            if let fav = favorites.first(where: { $0.skillId == skill.id }) {
                modelContext.delete(fav)
            }
        }
    }
}

// MARK: - Empty state

private struct FavoritesEmptyState: View {
    var body: some View {
        VStack {
            Spacer()
            VStack(spacing: 16) {
                Image(systemName: "heart")
                    .font(.largeTitle)
                    .imageScale(.large)
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)

                Text("No favorites yet")
                    .font(.title3.bold())
                    .foregroundStyle(.primary)

                Text("Tap the heart on any prompt to save it here.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(28)
            .frame(maxWidth: .infinity)
            .compatGlass(in: .rect(cornerRadius: 24))
            .padding(.horizontal, 32)
            Spacer()
        }
    }
}
