import SwiftUI

// MARK: - MacSearchView
//
// Toolbar search field at the top, filter chips for category narrowing
// underneath, then a list of matching skills. Empty state suggests a few
// categories. Selecting a row populates the detail column.

struct MacSearchView: View {

    @Binding var selectedSkill: Skill?

    @Environment(SkillStore.self) private var store

    @AppStorage(AppStorageKey.recentSearches) private var recentSearchesRaw: String = "[]"
    @State private var selectedFilter: String? = nil
    @FocusState private var searchFieldFocused: Bool

    private var recentSearches: [String] {
        guard let data = recentSearchesRaw.data(using: .utf8),
              let arr = try? JSONDecoder().decode([String].self, from: data)
        else { return [] }
        return arr
    }

    private var filteredResults: [Skill] {
        guard let filter = selectedFilter else { return store.searchResults }
        return store.searchResults.filter { $0.category == filter }
    }

    var body: some View {
        @Bindable var store = store

        VStack(spacing: 0) {
            MacPageHeader(
                icon: "magnifyingglass",
                title: String(localized: "Search"),
                subtitle: store.searchQuery.isEmpty
                    ? String(localized: "Search across \(store.skills.count.formatted()) titles, prompts, categories, and tags")
                    : "\(filteredResults.count.formatted()) result\(filteredResults.count == 1 ? "" : "s") for \"\(store.searchQuery)\""
            )

            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("Search skills, prompts, tags…", text: $store.searchQuery)
                        .textFieldStyle(.plain)
                        .focused($searchFieldFocused)
                        .font(.body)
                        .onSubmit { recordSearch(store.searchQuery) }
                    if !store.searchQuery.isEmpty {
                        Button {
                            store.searchQuery = ""
                            selectedFilter = nil
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("Clear search")
                    }
                }
                .padding(10)
                .background(.regularMaterial, in: .rect(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(searchFieldFocused ? Color.brandAccent : Color.secondary.opacity(0.18),
                                lineWidth: searchFieldFocused ? 1.5 : 1)
                )
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)

            if store.searchQuery.isEmpty {
                idleContent
            } else if filteredResults.isEmpty {
                MacSearchNoResults(query: store.searchQuery)
            } else {
                resultsContent
            }
        }
        .background { MacBrandBackground() }
        .navigationTitle(Text("Search"))
        .navigationSubtitle(store.searchQuery.isEmpty
                            ? "Search all \(store.skills.count) prompts"
                            : "\(filteredResults.count) result\(filteredResults.count == 1 ? "" : "s")")
        .onAppear { searchFieldFocused = true }
    }

    // MARK: - Results

    private var resultsContent: some View {
        VStack(spacing: 0) {
            if !filterCategories.isEmpty {
                MacFilterChipsBar(
                    categories: filterCategories,
                    selected: $selectedFilter
                )
                .padding(.horizontal, 20)
                .padding(.bottom, 10)
            }

            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(filteredResults) { skill in
                        Button {
                            selectedSkill = skill
                        } label: {
                            MacSkillCardRow(skill: skill)
                        }
                        .buttonStyle(.plain)
                        .contextMenu { MacSkillContextMenu(skill: skill, onOpen: { selectedSkill = $0 }) }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
                .frame(maxWidth: 820, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var filterCategories: [String] {
        var seen = Set<String>()
        var ordered: [String] = []
        for skill in store.searchResults where !seen.contains(skill.category) {
            seen.insert(skill.category)
            ordered.append(skill.category)
            if ordered.count >= 10 { break }
        }
        return ordered
    }

    // MARK: - Idle

    @ViewBuilder
    private var idleContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if !recentSearches.isEmpty {
                    MacRecentSearchesSection(
                        queries: recentSearches,
                        onTap: { query in
                            @Bindable var store = store
                            store.searchQuery = query
                        },
                        onClear: { recentSearchesRaw = "[]" }
                    )
                }

                MacSuggestedSection(
                    skills: Array(store.macEditorsPicks.prefix(6)),
                    onTap: { selectedSkill = $0 }
                )
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func recordSearch(_ raw: String) {
        let query = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        var list = recentSearches
        list.removeAll { $0.caseInsensitiveCompare(query) == .orderedSame }
        list.insert(query, at: 0)
        list = Array(list.prefix(8))
        if let data = try? JSONEncoder().encode(list),
           let str = String(data: data, encoding: .utf8) {
            recentSearchesRaw = str
        }
    }
}

// MARK: - Filter chips

private struct MacFilterChipsBar: View {
    let categories: [String]
    @Binding var selected: String?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                MacChip(label: "All", isSelected: selected == nil) { selected = nil }
                ForEach(categories, id: \.self) { cat in
                    MacChip(label: cat, isSelected: selected == cat) {
                        selected = (selected == cat) ? nil : cat
                    }
                }
            }
        }
        .scrollClipDisabled()
    }
}

private struct MacChip: View {
    let label: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .foregroundStyle(isSelected ? .white : .primary)
                .background {
                    if isSelected {
                        Capsule().fill(Color.brandAccent)
                    } else {
                        Capsule().fill(.regularMaterial)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }
}

// MARK: - Recent searches

private struct MacRecentSearchesSection: View {
    let queries: [String]
    let onTap: (String) -> Void
    let onClear: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Recent searches")
                    .font(.title3.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Clear", action: onClear)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.secondary)
                    .buttonStyle(.plain)
            }

            VStack(spacing: 0) {
                ForEach(Array(queries.enumerated()), id: \.element) { idx, query in
                    Button {
                        onTap(query)
                    } label: {
                        HStack {
                            Image(systemName: "clock")
                                .foregroundStyle(.secondary)
                            Text(query)
                                .foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: "arrow.up.left")
                                .foregroundStyle(.secondary)
                                .font(.subheadline)
                        }
                        .font(.body)
                        .padding(.vertical, 10)
                        .padding(.horizontal, 14)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if idx < queries.count - 1 {
                        Divider().padding(.leading, 40)
                    }
                }
            }
            .background(.regularMaterial, in: .rect(cornerRadius: 12))
        }
    }
}

private struct MacSuggestedSection: View {
    let skills: [Skill]
    let onTap: (Skill) -> Void

    var body: some View {
        if skills.isEmpty {
            EmptyView()
        } else {
            VStack(alignment: .leading, spacing: 12) {
                Text("Suggested")
                    .font(.title3.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)

                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(skills) { skill in
                            Button { onTap(skill) } label: {
                                MacCompactCard(skill: skill)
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
}

// MARK: - No results

private struct MacSearchNoResults: View {
    let query: String

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "questionmark.circle")
                .font(.system(size: 56, weight: .light))
                .foregroundStyle(.tint)
            Text("No results for \"\(query)\"")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
            Text("Try a different keyword or browse Categories.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(32)
    }
}
