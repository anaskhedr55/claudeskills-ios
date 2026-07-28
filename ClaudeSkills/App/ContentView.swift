import SwiftUI
import SwiftData

// MARK: - Root

struct ContentView: View {

    @State private var store = SkillStore.shared
    @State private var storeKit = StoreManager.shared
    @StateObject private var router = DeepLinkRouter.shared
    @Environment(\.horizontalSizeClass) private var hSizeClass
    @Environment(\.modelContext) private var modelContext

    @Query private var favorites: [Favorite]
    @Query(sort: \SkillUsage.lastUsedAt, order: .reverse) private var usages: [SkillUsage]

    @AppStorage(AppStorageKey.hasSeenWelcomeV3) private var hasSeenWelcomeV3 = false
    @AppStorage(AppStorageKey.hasSeenOnboardingV1) private var hasSeenOnboardingV1 = false
    @AppStorage(AppStorageKey.appearance) private var appearanceRaw: String = AppearanceMode.defaultRaw

    @State private var deepLinkedSkill: Skill?

    private var appearance: AppearanceMode {
        AppearanceMode(rawValue: appearanceRaw) ?? .dark
    }

    /// True while EITHER the onboarding screen OR the welcome screen
    /// should still be presented. Once both flags flip to true, the cover
    /// dismisses and the main app appears.
    private var gateBinding: Binding<Bool> {
        Binding(
            get: { !hasSeenOnboardingV1 || !hasSeenWelcomeV3 },
            set: { _ in }
        )
    }

    var body: some View {
        Group {
            if hSizeClass == .regular {
                RootSplitView()
            } else {
                RootTabView()
            }
        }
        .environment(store)
        .environment(storeKit)
        .tint(.brandAccent)
        .preferredColorScheme(appearance.colorScheme)
        .fullScreenCover(isPresented: gateBinding) {
            // Single cover so SwiftUI only manages one presentation at a time.
            // Onboarding plays first (fresh install), then Welcome takes over
            // automatically when the onboarding flag flips to true.
            if !hasSeenOnboardingV1 {
                OnboardingView {
                    hasSeenOnboardingV1 = true
                }
                .interactiveDismissDisabled(true)
            } else if !hasSeenWelcomeV3 {
                WelcomeView {
                    hasSeenWelcomeV3 = true
                }
                .interactiveDismissDisabled(true)
            }
        }
        .task {
            store.dedupeIfNeeded(modelContext: modelContext)
            await SpotlightIndexer.shared.reindexHotSlices(
                favoriteIDs: favorites.map(\.skillId),
                recentIDs: usages.prefix(20).map(\.skillId)
            )
        }
        // 4-second active-browsing fallback for the review prompt:
        // once the onboarding + welcome covers are both gone, give the
        // user a moment to settle in, then ask. `task(id:)` ties this to
        // the welcome flag so it fires *after* the user dismisses welcome
        // — not on a cold app launch where the user might still be in
        // the gates.
        .task(id: hasSeenWelcomeV3) {
            guard hasSeenOnboardingV1, hasSeenWelcomeV3 else { return }
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            ReviewPrompter.registerActiveBrowsing()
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
            .environment(storeKit)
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
                        Label(dest.title, systemImage: dest.systemImage)
                    }
                    .accessibilityLabel(dest.title)
                    .accessibilityHint("Open \(dest.title)")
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
                .help("Search skills (⌘F)")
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
