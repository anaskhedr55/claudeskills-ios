import SwiftUI

/// Owns the `.searchable` modifier so the iOS 26 `Tab(role: .search)` pill
/// morphs straight into a writable search field. Now with filter chips,
/// recent searches, and suggested searches.
struct SearchView: View {

    @Environment(SkillStore.self) private var store

    @AppStorage(AppStorageKey.recentSearches) private var recentSearchesRaw: String = "[]"

    @State private var selectedFilter: String? = nil

    /// Recent searches, decoded from a JSON array string in AppStorage so
    /// AppStorage can hold a primitive.
    private var recentSearches: [String] {
        guard let data = recentSearchesRaw.data(using: .utf8),
              let arr = try? JSONDecoder().decode([String].self, from: data)
        else { return [] }
        return arr
    }

    /// Results filtered by the optional category chip.
    private var filteredResults: [Skill] {
        guard let filter = selectedFilter else { return store.searchResults }
        return store.searchResults.filter { $0.category == filter }
    }

    var body: some View {
        @Bindable var store = store

        NavigationStack {
            Group {
                if store.searchQuery.isEmpty {
                    idleContent
                } else if filteredResults.isEmpty {
                    SearchNoResults(query: store.searchQuery)
                } else {
                    resultsList
                }
            }
            .background { BrandBackground() }
            .navigationTitle("Search")
            .navigationBarTitleDisplayMode(.large)
            .searchable(
                text: $store.searchQuery,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: Text("Search skills, prompts, tags…")
            )
            .onSubmit(of: .search) {
                recordSearch(store.searchQuery)
            }
            .onChange(of: store.searchQuery) { _, _ in
                // Clear the filter when query clears so the chip doesn't linger.
                if store.searchQuery.isEmpty { selectedFilter = nil }
            }
            .navigationDestination(for: Skill.self) { skill in
                SkillDetailView(skill: skill)
            }
        }
    }

    // MARK: - Idle (no query)

    @ViewBuilder
    private var idleContent: some View {
        if recentSearches.isEmpty {
            SearchEmptyState()
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 24) {
                    if !recentSearches.isEmpty {
                        RecentSearchesSection(
                            queries: recentSearches,
                            onTap: { query in
                                store.searchQuery = query
                            },
                            onClear: {
                                clearRecents()
                            }
                        )
                    }

                    SuggestedSection(skills: store.editorsPicks.prefix(6).map { $0 })
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: 800)
                .frame(maxWidth: .infinity)
            }
            .scrollContentBackground(.hidden)
        }
    }

    // MARK: - Results

    private var resultsList: some View {
        VStack(spacing: 0) {
            FilterChipsBar(
                categories: filterCategories,
                selected: $selectedFilter
            )
            .padding(.horizontal, 16)
            .padding(.vertical, 8)

            List(filteredResults) { skill in
                NavigationLink(value: skill) {
                    SkillRow(skill: skill)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .frame(maxWidth: 800)
            .frame(maxWidth: .infinity)
        }
    }

    private var filterCategories: [String] {
        var seen = Set<String>()
        var ordered: [String] = []
        for skill in store.searchResults where !seen.contains(skill.category) {
            seen.insert(skill.category)
            ordered.append(skill.category)
            if ordered.count >= 8 { break }
        }
        return ordered
    }

    // MARK: - Recent search persistence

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

    private func clearRecents() {
        recentSearchesRaw = "[]"
    }
}

// MARK: - Filter chips

private struct FilterChipsBar: View {
    let categories: [String]
    @Binding var selected: String?

    var body: some View {
        if categories.isEmpty {
            EmptyView()
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Chip(
                        label: "All",
                        isSelected: selected == nil,
                        action: { selected = nil }
                    )
                    ForEach(categories, id: \.self) { cat in
                        Chip(
                            label: cat,
                            isSelected: selected == cat,
                            action: {
                                selected = (selected == cat) ? nil : cat
                            }
                        )
                    }
                }
                .padding(.horizontal, 4)
            }
            .scrollClipDisabled()
        }
    }
}

private struct Chip: View {
    let label: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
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
        .accessibilityHint("Filter results by \(label)")
    }
}

// MARK: - Recent searches section

private struct RecentSearchesSection: View {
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
                    .accessibilityHint("Removes all recent searches")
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
                        .padding(.vertical, 12)
                        .padding(.horizontal, 16)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(query). Tap to search again.")

                    if idx < queries.count - 1 {
                        Divider().padding(.leading, 44)
                    }
                }
            }
            .glassEffect(in: .rect(cornerRadius: 18))
        }
    }
}

// MARK: - Suggested

private struct SuggestedSection: View {
    let skills: [Skill]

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
                            NavigationLink(value: skill) {
                                CompactSkillCard(skill: skill)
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
}

// MARK: - Empty state before typing (when no recents)

private struct SearchEmptyState: View {
    var body: some View {
        VStack {
            Spacer()
            VStack(spacing: 16) {
                Image(systemName: "magnifyingglass")
                    .font(.largeTitle)
                    .imageScale(.large)
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)

                Text("Search all skills")
                    .font(.title3.bold())
                    .foregroundStyle(.primary)

                Text("Search across titles, prompts, categories, and tags.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(28)
            .frame(maxWidth: .infinity)
            .glassEffect(in: .rect(cornerRadius: 24))
            .padding(.horizontal, 32)
            Spacer()
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - No results

private struct SearchNoResults: View {
    let query: String

    var body: some View {
        VStack {
            Spacer()
            VStack(spacing: 16) {
                Image(systemName: "questionmark.circle")
                    .font(.largeTitle)
                    .imageScale(.large)
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)

                Text("No results for \"\(query)\"")
                    .font(.title3.bold())
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)

                Text("Try a different keyword or browse categories.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(28)
            .frame(maxWidth: .infinity)
            .glassEffect(in: .rect(cornerRadius: 24))
            .padding(.horizontal, 32)
            Spacer()
        }
        .accessibilityElement(children: .combine)
    }
}
