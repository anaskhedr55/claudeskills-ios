import SwiftUI

struct CategoriesView: View {

    @Environment(SkillStore.self) private var store

    // Adaptive grid — iPhone shows 2 cols, iPad/Mac scale to 3-5.
    private let columns = [
        GridItem(.adaptive(minimum: 170), spacing: 12)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                CompatGlassContainer(spacing: 4) {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(store.categories) { category in
                            NavigationLink(value: category) {
                                CategoryCard(category: category)
                            }
                            .buttonStyle(.plain)
                            .cardHover()
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: 1100)
                .frame(maxWidth: .infinity)
            }
            .scrollContentBackground(.hidden)
            .background { BrandBackground() }
            .navigationTitle("Browse Prompts")
            .navigationBarTitleDisplayMode(.large)
            .navigationDestination(for: SkillCategory.self) { category in
                CategoryDetailView(category: category)
            }
        }
    }
}

// MARK: - Category Card

struct CategoryCard: View {

    let category: SkillCategory

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: category.systemImage)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 36, height: 36)
                .accessibilityHidden(true)

            Spacer()

            VStack(alignment: .leading, spacing: 2) {
                Text(LocalizedStringKey(category.name))
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text("\(category.count) prompts")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 120, alignment: .leading)
        .compatGlass(in: .rect(cornerRadius: 20))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(category.name), \(category.count) prompts")
        .accessibilityHint("Opens \(category.name) prompts")
        .accessibilityAddTraits(.isButton)
    }
}
