import SwiftUI
import SwiftData

// MARK: - Root

struct ContentView: View {

    @State private var store = SkillStore.shared
    @StateObject private var router = DeepLinkRouter.shared
    @Environment(\.horizontalSizeClass) private var hSizeClass
    @Environment(\.modelContext) private var modelContext

    @Query private var favorites: [Favorite]
    @Query(sort: \SkillUsage.lastUsedAt, order: .reverse) private var usages: [SkillUsage]

    @AppStorage(AppStorageKey.hasSeenWelcomeV2) private var hasSeenWelcomeV2 = false
    @AppStorage(AppStorageKey.appearance) private var appearanceRaw: String = AppearanceMode.defaultRaw

    @State private var deepLinkedSkill: Skill?

    private var appearance: AppearanceMode {
        AppearanceMode(rawValue: appearanceRaw) ?? .dark
    }

    /// Favourite rows resolved to real Skills, newest first — what the watch shows.
    private var resolvedFavorites: [Skill] {
        favorites
            .sorted { $0.addedAt > $1.addedAt }
            .compactMap { store.skill(id: $0.skillId) }
    }

    var body: some View {
        Group {
            // First-run gate. Swapping the root view (rather than stacking a
            // `.fullScreenCover` alongside the deep-link `.sheet` below) keeps
            // SwiftUI from having to arbitrate two presentations on one view.
            if !hasSeenWelcomeV2 {
                OnboardingPagerView {
                    hasSeenWelcomeV2 = true
                }
                .transition(.opacity)
            } else if hSizeClass == .regular {
                RootSplitView()
            } else {
                RootTabView()
            }
        }
        .animation(.easeInOut(duration: 0.25), value: hasSeenWelcomeV2)
        .environment(store)
        .environment(StoreManager.shared)
        .tint(.brandAccent)
        // Keep the Apple Watch in step with favourites. Cheap to call on every
        // change — WatchConnectivity coalesces and only the newest context survives.
        .task {
            PhoneConnectivityManager.shared.skillProvider = { store.skill(id: $0) }
            PhoneConnectivityManager.shared.pushFavorites(resolvedFavorites)
        }
        .onChange(of: favorites) { _, _ in
            PhoneConnectivityManager.shared.pushFavorites(resolvedFavorites)
        }
        // While onboarding is up it drives its own scheme per page, so don't
        // force the app appearance over it.
        .preferredColorScheme(hasSeenWelcomeV2 ? appearance.colorScheme : nil)
        .task {
            store.dedupeIfNeeded(modelContext: modelContext)
            await SpotlightIndexer.shared.reindexHotSlices(
                favoriteIDs: favorites.map(\.skillId),
                recentIDs: usages.prefix(20).map(\.skillId)
            )
        }
        .onOpenURL { url in
            handleDeepLink(url)
        }
        .onChange(of: router.pendingSkillID) { _, new in
            if let id = new, let skill = store.skill(id: id) {
                deepLinkedSkill = skill
                router.pendingSkillID = nil
            }
        }
        .sheet(item: $deepLinkedSkill) { skill in
            NavigationStack {
                SkillDetailView(skill: skill)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Done") { deepLinkedSkill = nil }
                        }
                    }
            }
            .environment(store)
            .environment(StoreManager.shared)
            .tint(.brandAccent)
            .preferredColorScheme(appearance.colorScheme)
            .presentationDetents([.large])
        }
    }

    private func handleDeepLink(_ url: URL) {
        guard url.scheme == DeepLink.scheme,
              url.host == "skill",
              !url.lastPathComponent.isEmpty
        else { return }
        DeepLinkRouter.shared.requestOpen(skillID: url.lastPathComponent)
    }
}

// MARK: - Compact tab layout (iPhone)

/// Native iOS 26 `TabView` with a dedicated `.search`-role tab.
private struct RootTabView: View {
    var body: some View {
        TabView {
            Tab("Home", systemImage: "house") { HomeView() }
            Tab("Categories", systemImage: "square.grid.2x2") { CategoriesView() }
            Tab("Favorites", systemImage: "heart") { FavoritesView() }
            Tab("Settings", systemImage: "gearshape") { SettingsView() }
            Tab(role: .search) { SearchView() }
        }
    }
}

// MARK: - Regular split layout (iPad / Mac Designed-for-iPad)

enum RootDestination: String, Hashable, CaseIterable, Identifiable {
    case home, categories, favorites, search, settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home:       return "Home"
        case .categories: return "Categories"
        case .favorites:  return "Favorites"
        case .search:     return "Search"
        case .settings:   return "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .home:       return "house"
        case .categories: return "square.grid.2x2"
        case .favorites:  return "heart"
        case .search:     return "magnifyingglass"
        case .settings:   return "gearshape"
        }
    }
}

private struct RootSplitView: View {

    @State private var selection: RootDestination? = .home
    @State private var columnVisibility: NavigationSplitViewVisibility = .automatic

    @AppStorage(AppStorageKey.signedInUserName) private var signedInUserName: String = ""
    @AppStorage(AppStorageKey.signedInUserID)   private var signedInUserID: String   = ""

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebar
        } detail: {
            detail
        }
        .navigationSplitViewStyle(.balanced)
        .onReceive(NotificationCenter.default.publisher(for: .navigateToDestination)) { note in
            if let raw = note.object as? String,
               let dest = RootDestination(rawValue: raw) {
                selection = dest
            }
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        List(selection: $selection) {
            Section {
                ForEach(RootDestination.allCases) { dest in
                    NavigationLink(value: dest) {
                        Label(LocalizedStringKey(dest.title), systemImage: dest.systemImage)
                    }
                    .accessibilityLabel(LocalizedStringKey(dest.title))
                }
            } header: {
                Text("Library")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Prompt Mint")
        .listStyle(.sidebar)
        .navigationSplitViewColumnWidth(min: 220, ideal: 260, max: 320)
    }

    // MARK: - Detail

    @ViewBuilder
    private var detail: some View {
        Group {
            switch selection ?? .home {
            case .home:       HomeView()
            case .categories: CategoriesView()
            case .favorites:  FavoritesView()
            case .search:     SearchView()
            case .settings:   SettingsView()
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    selection = .search
                } label: {
                    Label("Search", systemImage: "magnifyingglass")
                }
                .keyboardShortcut("f", modifiers: .command)
                .help("Search prompts (⌘F)")
            }
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    if signedInUserID.isEmpty {
                        Button {
                            selection = .settings
                        } label: {
                            Label("Sign in", systemImage: "person.crop.circle.badge.plus")
                        }
                    } else {
                        Label(signedInUserName.isEmpty ? "Signed in" : signedInUserName,
                              systemImage: "person.crop.circle.fill")
                        Divider()
                        Button {
                            selection = .settings
                        } label: {
                            Label("Account Settings", systemImage: "gear")
                        }
                    }
                    Divider()
                    Button {
                        selection = .settings
                    } label: {
                        Label("Settings…", systemImage: "gearshape")
                    }
                    .keyboardShortcut(",", modifiers: .command)
                } label: {
                    Image(systemName: signedInUserID.isEmpty
                          ? "person.crop.circle"
                          : "person.crop.circle.fill")
                }
                .help(signedInUserID.isEmpty ? "Account" : "Signed in as \(signedInUserName)")
            }
        }
    }
}

// MARK: - Shared brand backdrop

struct BrandBackground: View {
    var body: some View {
        Color(.systemGroupedBackground)
            .ignoresSafeArea()
    }
}
