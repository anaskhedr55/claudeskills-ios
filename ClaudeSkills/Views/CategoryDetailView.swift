import SwiftUI

struct CategoryDetailView: View {

    @Environment(SkillStore.self) private var store
    let category: SkillCategory

    var body: some View {
        let skills = store.skills(in: category.name)
        let subcategories = store.subcategories(in: category.name)

        List {
            if subcategories.isEmpty {
                // Flat list
                ForEach(skills) { skill in
                    NavigationLink(value: skill) {
                        SkillRow(skill: skill)
                    }
                }
            } else {
                // Grouped by subcategory
                ForEach(subcategories, id: \.self) { sub in
                    Section(sub) {
                        ForEach(store.skills(in: category.name, subcategory: sub)) { skill in
                            NavigationLink(value: skill) {
                                SkillRow(skill: skill)
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background { BrandBackground() }
        .navigationTitle(category.name)
        .navigationBarTitleDisplayMode(.large)
        .navigationDestination(for: Skill.self) { skill in
            SkillDetailView(skill: skill)
        }
    }
}

// MARK: - Skill Row

struct SkillRow: View {
    let skill: Skill

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(skill.title)
                .font(.body)
                .foregroundStyle(.primary)

            Text(skill.description)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(skill.title). \(skill.description)")
    }
}
