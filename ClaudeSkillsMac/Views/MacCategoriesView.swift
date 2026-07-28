import SwiftUI

// MARK: - MacCategoriesView
//
// Master/detail inside the content column: top half is the category grid,
// bottom half is the skill list for the selected category. On Mac users
// can switch categories without losing the detail column's selected skill.

struct MacCategoriesView: View {

    @Binding var selectedCategory: SkillCategory?
    let onSelectSkill: (Skill) -> Void

    @Environment(SkillStore.self) private var store

    var body: some View {
        VStack(spacing: 0) {
            MacPageHeader(
                icon: "square.grid.2x2",
                title: selectedCategory?.name ?? String(localized: "Categories"),
                subtitle: selectedCategory.map { String(localized: "\($0.count) prompts in \($0.name)") }
                    ?? String(localized: "Browse \(store.categories.count) categories of curated prompts")
            )

            // When nothing is selected, the grid takes the full column. As
            // soon as a category is chosen, a vertical split appears with
            // the grid on top and the category's skills underneath.
            if selectedCategory == nil {
                categoryGrid
            } else {
                VSplitView {
                    categoryGrid
                        .frame(minHeight: 220, idealHeight: 280)
                    categorySkills
                        .frame(minHeight: 260)
                }
            }
        }
        .background { MacBrandBackground() }
        .navigationTitle(selectedCategory?.name ?? String(localized: "Categories"))
        .navigationSubtitle(selectedCategory.map { String(localized: "\($0.count) prompts") } ?? String(localized: "Browse \(store.categories.count) categories"))
    }

    // MARK: - Top: category grid

    private var categoryGrid: some View {
        ScrollView {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 200), spacing: 12)],
                spacing: 12
            ) {
                ForEach(store.categories) { category in
                    Button {
                        selectedCategory = category
                    } label: {
                        MacCategoryCard(
                            category: category,
                            isSelected: selectedCategory?.id == category.id
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .frame(maxWidth: 1100, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Bottom: skills for selected category

    @ViewBuilder
    private var categorySkills: some View {
        if let category = selectedCategory {
            let subcategories = store.subcategories(in: category.name)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    if subcategories.isEmpty {
                        ForEach(store.skills(in: category.name)) { skill in
                            Button { onSelectSkill(skill) } label: {
                                MacSkillCardRow(skill: skill)
                            }
                            .buttonStyle(.plain)
                            .contextMenu { MacSkillContextMenu(skill: skill, onOpen: onSelectSkill) }
                        }
                    } else {
                        ForEach(subcategories, id: \.self) { sub in
                            Text(sub.uppercased())
                                .font(.caption.weight(.semibold))
                                .ltrTracking(0.5)
                                .foregroundStyle(.secondary)
                                .padding(.top, 8)
                            ForEach(store.skills(in: category.name, subcategory: sub)) { skill in
                                Button { onSelectSkill(skill) } label: {
                                    MacSkillCardRow(skill: skill)
                                }
                                .buttonStyle(.plain)
                                .contextMenu { MacSkillContextMenu(skill: skill, onOpen: onSelectSkill) }
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .frame(maxWidth: 820, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            VStack(spacing: 16) {
                ZStack {
                    Circle().fill(Color.brandAccent.opacity(0.14))
                        .frame(width: 84, height: 84)
                    Image(systemName: "hand.point.up.left")
                        .font(.system(size: 36, weight: .semibold))
                        .foregroundStyle(.tint)
                }
                .accessibilityHidden(true)
                Text("Choose a category above")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.primary)
                Text("Pick a category to see the prompts inside.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

// MARK: - Category card

private struct MacCategoryCard: View {

    let category: SkillCategory
    let isSelected: Bool

    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(isSelected ? Color.brandAccent.opacity(0.20) : Color.brandAccent.opacity(0.14))
                    .frame(width: 38, height: 38)
                Image(systemName: category.systemImage)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.tint)
            }
            .accessibilityHidden(true)

            Spacer(minLength: 6)

            Text(LocalizedStringKey(category.name))
                .font(.headline)
                .foregroundStyle(.primary)
                .lineLimit(1)

            Text("\(category.count) prompts")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 120, alignment: .leading)
        .background(.regularMaterial, in: .rect(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(strokeColor, lineWidth: isSelected ? 2 : (hovering ? 1.5 : 1))
        )
        .shadow(color: .black.opacity(hovering ? 0.14 : 0), radius: hovering ? 8 : 0, y: hovering ? 3 : 0)
        .scaleEffect(hovering && !isSelected ? 1.02 : 1.0)
        .animation(.easeOut(duration: 0.15), value: hovering)
        .animation(.easeOut(duration: 0.18), value: isSelected)
        .onHover { hovering = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(category.name), \(category.count) prompts")
        .accessibilityHint("Show prompts in \(category.name)")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var strokeColor: Color {
        if isSelected { return Color.brandAccent }
        return hovering ? Color.brandAccent.opacity(0.4) : Color.secondary.opacity(0.12)
    }
}

// MARK: - Skill row (Mac)

struct MacSkillRow: View {

    let skill: Skill

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(skill.title)
                .font(.body)
                .foregroundStyle(.primary)
                .lineLimit(1)
            Text(skill.description)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(skill.title). \(skill.description)")
    }
}
