import SwiftUI
import SwiftData

// MARK: - MacHomeView
//
// Desktop-flavored landing view: greeting header, "Continue where you
// left off", and horizontally-scrolling rails for Editor's Picks,
// Recently used, Trending, Productivity, Coding, Content Creation, and
// Popular categories. Clicking a card calls onSelectSkill so the detail
// column updates.

struct MacHomeView: View {

    let onSelectSkill: (Skill) -> Void
    let onSelectCategory: (SkillCategory) -> Void

    @Environment(SkillStore.self) private var store
    @Environment(\.modelContext)  private var modelContext

    @Query(sort: \Favorite.addedAt, order: .reverse) private var favorites: [Favorite]
    @Query(sort: \SkillUsage.lastUsedAt, order: .reverse) private var usages: [SkillUsage]

    @AppStorage(AppStorageKey.signedInUserName) private var signedInUserName: String = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                MacGreetingHeader(name: signedInUserName)
                    .padding(.top, 8)

                if let resume = resumeSkill {
                    MacContinueSection(skill: resume, onTap: onSelectSkill)
                }

                MacEditorialRail(
                    title: "Editor's Picks",
                    skills: store.macEditorsPicks,
                    style: .featured,
                    onTap: onSelectSkill
                )

                if !recentSkills.isEmpty {
                    MacEditorialRail(
                        title: "Recently used",
                        skills: recentSkills,
                        style: .compact,
                        onTap: onSelectSkill
                    )
                }

                MacEditorialRail(
                    title: "Trending",
                    skills: store.macTrending,
                    style: .featured,
                    onTap: onSelectSkill
                )

                MacEditorialRail(
                    title: "Productivity",
                    skills: store.macProductivity,
                    style: .compact,
                    onTap: onSelectSkill
                )

                MacEditorialRail(
                    title: "Coding",
                    skills: store.macCoding,
                    style: .compact,
                    onTap: onSelectSkill
                )

                MacEditorialRail(
                    title: "Content Creation",
                    skills: store.macContentCreation,
                    style: .compact,
                    onTap: onSelectSkill
                )

                if !popularCategories.isEmpty {
                    MacPopularCategoriesSection(
                        categories: popularCategories,
                        onTap: onSelectCategory
                    )
                }

                if !favoriteSkills.isEmpty {
                    MacFavoritesPreviewSection(
                        skills: favoriteSkills,
                        onTap: onSelectSkill
                    )
                }

                Color.clear.frame(height: 24)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 20)
            .frame(maxWidth: 1100, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background { MacBrandBackground() }
        .navigationTitle(Text("Home"))
    }

    // MARK: - Derived

    private var resumeSkill: Skill? {
        usages.lazy
            .compactMap { use in store.skills.first(where: { $0.id == use.skillId }) }
            .first
    }

    private var recentSkills: [Skill] {
        let resumeID = resumeSkill?.id
        var collected: [Skill] = []
        for usage in usages where usage.skillId != resumeID {
            if let skill = store.skills.first(where: { $0.id == usage.skillId }) {
                collected.append(skill)
                if collected.count >= 8 { break }
            }
        }
        return collected
    }

    private var popularCategories: [SkillCategory] {
        Array(store.categories.sorted { $0.count > $1.count }.prefix(8))
    }

    private var favoriteSkills: [Skill] {
        favorites.prefix(8).compactMap { fav in
            store.skills.first { $0.id == fav.skillId }
        }
    }
}

// MARK: - Greeting

private struct MacGreetingHeader: View {
    let name: String

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: .now)
        switch hour {
        case 5..<12:  return String(localized: "Good morning")
        case 12..<17: return String(localized: "Good afternoon")
        case 17..<22: return String(localized: "Good evening")
        default:      return "Hello"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(greeting + (name.isEmpty ? "" : ","))
                    .font(.system(.largeTitle, design: .default, weight: .bold))
                    .foregroundStyle(.primary)
                if !name.isEmpty {
                    Text(name)
                        .font(.system(.largeTitle, design: .default, weight: .bold))
                        .foregroundStyle(.tint)
                }
            }
            Text("What would you like to work on today?")
                .font(.title3)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Continue section

private struct MacContinueSection: View {
    let skill: Skill
    let onTap: (Skill) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            MacSectionHeader(title: "Continue where you left off")

            Button {
                onTap(skill)
            } label: {
                MacContinueCard(skill: skill)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Resume reading this prompt")
        }
    }
}

private struct MacContinueCard: View {
    let skill: Skill

    @State private var hovering = false

    var body: some View {
        HStack(alignment: .center, spacing: 18) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.brandAccent.opacity(0.22),
                                Color.brandAccent.opacity(0.10)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 56, height: 56)
                Image(systemName: SkillCategory.icon(for: skill.category))
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.tint)
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(skill.category.uppercased())
                    .font(.caption2.weight(.semibold))
                    .ltrTracking(0.6)
                    .foregroundStyle(.secondary)
                Text(skill.title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(skill.description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }

            Spacer(minLength: 12)

            ZStack {
                Circle()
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
                    .frame(width: 44, height: 44)
                    .shadow(color: Color.brandAccent.opacity(hovering ? 0.45 : 0.25),
                            radius: hovering ? 10 : 5, y: 2)
                Image(systemName: "arrow.right")
                    .font(.body.weight(.bold))
                    .foregroundStyle(.white)
            }
            .scaleEffect(hovering ? 1.05 : 1.0)
            .animation(.easeOut(duration: 0.15), value: hovering)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: .rect(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(hovering ? Color.brandAccent.opacity(0.4) : Color.secondary.opacity(0.12),
                        lineWidth: hovering ? 1.5 : 1)
        )
        .shadow(color: .black.opacity(hovering ? 0.18 : 0), radius: hovering ? 12 : 0, y: hovering ? 4 : 0)
        .animation(.easeOut(duration: 0.18), value: hovering)
        .onHover { hovering = $0 }
    }
}

// MARK: - Editorial rail

enum MacRailStyle {
    case featured, compact
}

struct MacEditorialRail: View {
    let title: String
    let skills: [Skill]
    let style: MacRailStyle
    let onTap: (Skill) -> Void

    var body: some View {
        if skills.isEmpty {
            EmptyView()
        } else {
            VStack(alignment: .leading, spacing: 12) {
                MacSectionHeader(title: title)

                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 14) {
                        ForEach(skills) { skill in
                            Button {
                                onTap(skill)
                            } label: {
                                switch style {
                                case .featured:
                                    MacFeaturedCard(skill: skill)
                                case .compact:
                                    MacCompactCard(skill: skill)
                                }
                            }
                            .buttonStyle(.plain)
                            .contextMenu { MacSkillContextMenu(skill: skill, onOpen: onTap) }
                        }
                    }
                    .padding(.horizontal, 2)
                    .padding(.vertical, 4)
                }
                .scrollClipDisabled()
            }
        }
    }
}

// MARK: - Cards

struct MacFeaturedCard: View {
    let skill: Skill

    @Environment(StoreManager.self) private var iap
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                Circle().fill(Color.brandAccent.opacity(0.18))
                    .frame(width: 40, height: 40)
                Image(systemName: SkillCategory.icon(for: skill.category))
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.tint)
            }
            .accessibilityHidden(true)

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
        .padding(16)
        .frame(width: 280, height: 200, alignment: .topLeading)
        .background(.regularMaterial, in: .rect(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(hovering ? Color.brandAccent.opacity(0.4) : Color.secondary.opacity(0.12),
                        lineWidth: hovering ? 1.5 : 1)
        )
        .proBadge(iap.isLocked(skill.id))
        .shadow(color: .black.opacity(hovering ? 0.18 : 0), radius: hovering ? 10 : 0, y: hovering ? 4 : 0)
        .scaleEffect(hovering ? 1.015 : 1.0)
        .animation(.easeOut(duration: 0.15), value: hovering)
        .onHover { hovering = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(skill.category). \(skill.title). \(skill.description)")
    }
}

struct MacCompactCard: View {
    let skill: Skill

    @Environment(StoreManager.self) private var iap
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                Circle().fill(Color.brandAccent.opacity(0.14))
                    .frame(width: 32, height: 32)
                Image(systemName: SkillCategory.icon(for: skill.category))
                    .font(.callout.weight(.semibold))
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
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(width: 200, height: 150, alignment: .topLeading)
        .background(.regularMaterial, in: .rect(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(hovering ? Color.brandAccent.opacity(0.4) : Color.secondary.opacity(0.12),
                        lineWidth: hovering ? 1.5 : 1)
        )
        .proBadge(iap.isLocked(skill.id))
        .shadow(color: .black.opacity(hovering ? 0.15 : 0), radius: hovering ? 8 : 0, y: hovering ? 3 : 0)
        .scaleEffect(hovering ? 1.02 : 1.0)
        .animation(.easeOut(duration: 0.15), value: hovering)
        .onHover { hovering = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(skill.title), in \(skill.category)")
    }
}

// MARK: - Popular categories

private struct MacPopularCategoriesSection: View {
    let categories: [SkillCategory]
    let onTap: (SkillCategory) -> Void

    private let columns = [GridItem(.adaptive(minimum: 220), spacing: 12)]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            MacSectionHeader(title: "Popular categories")

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(categories) { category in
                    Button {
                        onTap(category)
                    } label: {
                        MacPopularCategoryTile(category: category)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct MacPopularCategoryTile: View {
    let category: SkillCategory

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(Color.brandAccent.opacity(0.18))
                    .frame(width: 40, height: 40)
                Image(systemName: category.systemImage)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.tint)
            }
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
        .background(.regularMaterial, in: .rect(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.secondary.opacity(0.12))
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(category.name), \(category.count) prompts")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Favorites preview rail

private struct MacFavoritesPreviewSection: View {
    let skills: [Skill]
    let onTap: (Skill) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            MacSectionHeader(title: "Your favorites")

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(skills) { skill in
                        Button {
                            onTap(skill)
                        } label: {
                            MacFavoritePreviewCard(skill: skill)
                        }
                        .buttonStyle(.plain)
                        .contextMenu { MacSkillContextMenu(skill: skill, onOpen: onTap) }
                    }
                }
                .padding(.vertical, 4)
            }
            .scrollClipDisabled()
        }
    }
}

private struct MacFavoritePreviewCard: View {
    let skill: Skill

    @Environment(StoreManager.self) private var iap

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "heart.fill")
                    .font(.subheadline)
                    .foregroundStyle(Color.brandAccent)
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
        .frame(width: 220, height: 150, alignment: .topLeading)
        .background(.regularMaterial, in: .rect(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.secondary.opacity(0.12))
        )
        .proBadge(iap.isLocked(skill.id))
    }
}

// MARK: - Section header

struct MacSectionHeader: View {
    let title: String

    var body: some View {
        Text(LocalizedStringKey(title))
            .font(.title3.weight(.semibold))
            .foregroundStyle(.primary)
            .accessibilityAddTraits(.isHeader)
    }
}
