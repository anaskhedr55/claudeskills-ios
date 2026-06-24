import SwiftUI
import SwiftData

// MARK: - HomeView
//
// Premium landing surface — App-Store-style editorial rails over Liquid
// Glass. All card visuals live in Views/Components/SkillCards.swift so
// the widget extension can reuse them. Section content is driven by
// CuratedFeed extensions on SkillStore.

struct HomeView: View {

    @Environment(SkillStore.self) private var store
    @Environment(\.modelContext)  private var modelContext
    @Environment(\.horizontalSizeClass) private var hSizeClass

    @Query(sort: \Favorite.addedAt, order: .reverse) private var favorites: [Favorite]
    @Query(sort: \SkillUsage.lastUsedAt, order: .reverse) private var usages: [SkillUsage]

    @AppStorage(AppStorageKey.signedInUserName)  private var signedInUserName: String  = ""

    private var isRegular: Bool  { hSizeClass == .regular }

    // Size-class-aware card sizes.
    private var featuredSize: (CGFloat, CGFloat) { isRegular ? (340, 220) : (260, 200) }
    private var compactSize:  (CGFloat, CGFloat) { isRegular ? (220, 150) : (170, 130) }
    private var favSize:      (CGFloat, CGFloat) { isRegular ? (240, 160) : (180, 140) }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 32) {
                    BrandTitleHeader()
                        .padding(.top, 8)

                    GreetingHeader(name: signedInUserName)

                    if let resume = resumeSkill {
                        ContinueSection(skill: resume)
                    }

                    EditorialSection(
                        title: "Editor's Picks",
                        skills: store.editorsPicks,
                        size: featuredSize,
                        big: true
                    )

                    if !recentSkills.isEmpty {
                        EditorialSection(
                            title: "Recently used",
                            skills: recentSkills,
                            size: compactSize,
                            big: false
                        )
                    }

                    EditorialSection(
                        title: "Trending",
                        skills: store.trending,
                        size: featuredSize,
                        big: true
                    )

                    EditorialSection(
                        title: "Productivity",
                        skills: store.productivity,
                        size: compactSize,
                        big: false
                    )

                    EditorialSection(
                        title: "Coding",
                        skills: store.coding,
                        size: compactSize,
                        big: false
                    )

                    EditorialSection(
                        title: "Content Creation",
                        skills: store.contentCreation,
                        size: compactSize,
                        big: false
                    )

                    if !exploreCategories.isEmpty {
                        PopularCategoriesSection(categories: exploreCategories)
                    }

                    if !favoriteSkills.isEmpty {
                        FavoritesPreviewSection(skills: favoriteSkills, size: favSize)
                    }

                    Color.clear.frame(height: 80) // tab bar breathing room
                }
                .padding(.horizontal, 20)
                .frame(maxWidth: 1100)
                .frame(maxWidth: .infinity)
            }
            .scrollContentBackground(.hidden)
            .background { BrandBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Skill.self) { skill in
                SkillDetailView(skill: skill)
            }
            .navigationDestination(for: SkillCategory.self) { category in
                CategoryDetailView(category: category)
            }
        }
    }

    // MARK: - Derived data

    private var resumeSkill: Skill? {
        for usage in usages {
            if let skill = store.skills.first(where: { $0.id == usage.skillId }) {
                return skill
            }
        }
        return nil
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

    /// "Explore Prompts" rail — leads with the marketing category order, then
    /// fills with the app's most-populated categories. Filtered to categories
    /// that actually exist so every tile navigates somewhere real.
    private var exploreCategories: [SkillCategory] {
        let preferred = ["Writing", "Coding", "Business", "Marketing", "SEO",
                         "Design", "Education", "Productivity", "Social Media", "AI Tools"]
        let byName = Dictionary(store.categories.map { ($0.name.lowercased(), $0) },
                                uniquingKeysWith: { first, _ in first })
        var result: [SkillCategory] = []
        var used = Set<String>()
        for name in preferred {
            if let cat = byName[name.lowercased()], !used.contains(cat.id) {
                result.append(cat); used.insert(cat.id)
            }
        }
        for cat in store.categories.sorted(by: { $0.count > $1.count }) where result.count < 10 {
            if !used.contains(cat.id) { result.append(cat); used.insert(cat.id) }
        }
        return result
    }

    private var favoriteSkills: [Skill] {
        favorites.prefix(8).compactMap { fav in
            store.skills.first { $0.id == fav.skillId }
        }
    }

}

// MARK: - Brand title header
//
// Top-of-Home brand mark. Sits above the time-based greeting so the user
// always sees "Prompts Pro" as the dominant top-of-page title without
// needing a UINavigationBar (which fights with the editorial scroll).

private struct BrandTitleHeader: View {
    var body: some View {
        Text("Prompts Pro")
            .font(.system(.largeTitle, design: .default, weight: .bold))
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Greeting header

private struct GreetingHeader: View {
    let name: String

    private var greetingKey: LocalizedStringKey {
        let hour = Calendar.current.component(.hour, from: .now)
        switch hour {
        case 5..<12:  return "Good morning"
        case 12..<17: return "Good afternoon"
        case 17..<22: return "Good evening"
        default:      return "Hello"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                if name.isEmpty {
                    Text(greetingKey)
                        .font(.system(.title2, design: .default, weight: .semibold))
                        .foregroundStyle(.primary)
                } else {
                    Text("\(Text(greetingKey)),")
                        .font(.system(.title2, design: .default, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text(name)
                        .font(.system(.title2, design: .default, weight: .semibold))
                        .foregroundStyle(.tint)
                        .lineLimit(1)
                }
            }

            Text("What would you like Claude to help with today?")
                .font(.title3)
                .foregroundStyle(.secondary)
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Continue where you left off

private struct ContinueSection: View {
    let skill: Skill

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Continue where you left off")

            NavigationLink(value: skill) {
                ContinueCard(skill: skill)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Resume reading this skill")
        }
    }
}

// MARK: - Editorial section (shared by Editor's Picks / Trending / etc.)

private struct EditorialSection: View {
    let title: String
    let skills: [Skill]
    let size: (CGFloat, CGFloat)
    let big: Bool

    @Environment(StoreManager.self) private var iap

    var body: some View {
        if skills.isEmpty {
            EmptyView()
        } else {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: title)

                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: big ? 14 : 12) {
                        ForEach(skills) { skill in
                            NavigationLink(value: skill) {
                                Group {
                                    if big {
                                        FeaturedCard(skill: skill, width: size.0, height: size.1)
                                    } else {
                                        CompactSkillCard(skill: skill, width: size.0, height: size.1)
                                    }
                                }
                                .proBadge(iap.isLocked(skill.id))
                            }
                            .buttonStyle(.plain)
                            .contextMenu { SkillContextMenu(skill: skill) }
                            .cardHover()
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

// MARK: - Popular categories

private struct PopularCategoriesSection: View {
    let categories: [SkillCategory]

    private let columns = [GridItem(.adaptive(minimum: 200), spacing: 12)]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Explore Prompts")

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(categories) { category in
                    NavigationLink(value: category) {
                        PopularCategoryTile(category: category)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: - Favorites preview

private struct FavoritesPreviewSection: View {
    let skills: [Skill]
    let size: (CGFloat, CGFloat)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Your favorites")

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(skills) { skill in
                        NavigationLink(value: skill) {
                            FavoritePreviewCard(skill: skill, width: size.0, height: size.1)
                        }
                        .buttonStyle(.plain)
                        .contextMenu { SkillContextMenu(skill: skill) }
                    }
                }
                .padding(.vertical, 4)
            }
            .scrollClipDisabled()
        }
    }
}
