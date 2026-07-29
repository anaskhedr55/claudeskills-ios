import SwiftUI
import SwiftData

// MARK: - MacRootView
//
// Three-column NavigationSplitView: sidebar (destinations) | content
// (Home / Categories / Search / Favorites / Settings) | detail
// (SkillDetailView). The sidebar selection drives the content column;
// selecting a skill in the content column populates the detail column.

struct MacRootView: View {

    @State private var store = SkillStore.shared
    @State private var iap = StoreManager.shared
    @StateObject private var nav = MacNav.shared
    @Environment(\.modelContext) private var modelContext
    @Environment(\.layoutDirection) private var layoutDirection

    @Query private var favorites: [Favorite]

    @AppStorage(AppStorageKey.hasSeenWelcomeV2) private var hasSeenWelcomeV2 = false
    @AppStorage(AppStorageKey.appearance) private var appearanceRaw: String = AppearanceMode.defaultRaw

    @State private var selectedSkill: Skill?
    @State private var selectedCategory: SkillCategory?
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State private var showWelcome: Bool = false

    private var appearance: AppearanceMode {
        AppearanceMode(rawValue: appearanceRaw) ?? .dark
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebar
        } content: {
            contentColumn
                .navigationSplitViewColumnWidth(min: 480, ideal: 820)
        } detail: {
            // Cap the detail column so it doesn't dominate the window
            // when nothing is selected. When a skill is picked, the
            // detail view itself centers its content within this width.
            detailColumn
                .navigationSplitViewColumnWidth(min: 360, ideal: 440, max: 560)
        }
        .navigationSplitViewStyle(.balanced)
        .environment(store)
        .environment(iap)
        .tint(.brandAccent)
        .preferredColorScheme(appearance.colorScheme)
        .onAppear {
            store.dedupeIfNeededMac(modelContext: modelContext)
            showWelcome = !hasSeenWelcomeV2
        }
        .sheet(isPresented: $showWelcome) {
            MacWelcomeView {
                hasSeenWelcomeV2 = true
                showWelcome = false
            }
            .frame(minWidth: 520, minHeight: 540)
            .environment(store)
            .preferredColorScheme(appearance.colorScheme)
            .tint(.brandAccent)
        }
        .onOpenURL { url in
            handleDeepLink(url)
        }
        .onChange(of: nav.selection) { _, new in
            // Reset secondary selection when the user changes pane.
            if new != .categories { selectedCategory = nil }
            selectedSkill = nil
        }
        .onChange(of: nav.pendingSkillID) { _, id in
            if let id, let skill = store.skill(id: id) {
                selectedSkill = skill
                _ = nav.consumeSkill()
            }
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(spacing: 0) {
            MacSidebarBrand(skillCount: store.skills.count)
                .padding(.horizontal, 14)
                .padding(.top, 16)
                .padding(.bottom, 12)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    sidebarSection(
                        title: "Library",
                        destinations: MacDestination.allCases.filter { $0 != .settings }
                    )

                    sidebarSection(
                        title: "App",
                        destinations: [.settings]
                    )
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 12)
            }
        }
        .background(Color(nsColor: .underPageBackgroundColor))
        .navigationTitle("Prompt Mint")
        .navigationSplitViewColumnWidth(min: 220, ideal: 240, max: 280)
    }

    private func sidebarSection(title: String, destinations: [MacDestination]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(LocalizedStringKey(title))
                // Both uppercasing and letter-spacing break Arabic shaping
                // ("المكتبة" renders as "ا لمكتبة"), so apply neither in RTL.
                .textCase(layoutDirection == .rightToLeft ? nil : .uppercase)
                .font(.caption2.weight(.semibold))
                .ltrTracking(0.6)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.bottom, 2)

            ForEach(destinations) { dest in
                MacSidebarRow(
                    title: dest.title,
                    systemImage: dest.systemImage,
                    isSelected: nav.selection == dest
                ) {
                    nav.selection = dest
                }
            }
        }
    }

    // MARK: - Content column

    @ViewBuilder
    private var contentColumn: some View {
        Group {
            switch nav.selection {
            case .home:
                MacHomeView(
                    onSelectSkill: { selectedSkill = $0 },
                    onSelectCategory: { cat in
                        selectedCategory = cat
                        nav.selection = .categories
                    }
                )

            case .categories:
                MacCategoriesView(
                    selectedCategory: $selectedCategory,
                    onSelectSkill: { selectedSkill = $0 }
                )

            case .favorites:
                MacFavoritesView(
                    selectedSkill: $selectedSkill
                )

            case .search:
                MacSearchView(
                    selectedSkill: $selectedSkill
                )

            case .settings:
                MacSettingsView()
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    nav.selection = .search
                } label: {
                    Label("Search", systemImage: "magnifyingglass")
                }
                .keyboardShortcut("f", modifiers: .command)
                .help("Search skills (⌘F)")
            }

            ToolbarItem(placement: .primaryAction) {
                MacAccountMenu()
            }
        }
    }

    // MARK: - Detail column

    @ViewBuilder
    private var detailColumn: some View {
        if let skill = selectedSkill {
            MacSkillDetailView(skill: skill)
        } else {
            MacEmptyDetail()
        }
    }

    // MARK: - Deep link

    private func handleDeepLink(_ url: URL) {
        guard url.scheme == DeepLink.scheme,
              url.host == "skill",
              !url.lastPathComponent.isEmpty
        else { return }
        if let skill = store.skill(id: url.lastPathComponent) {
            selectedSkill = skill
        }
    }
}

// MARK: - Custom sidebar row (brand-orange selection)
//
// macOS overrides `List` sidebar selection with the *system* accent color
// when the user picks a specific accent in System Settings → Appearance.
// To honor the brand guideline (orange-coral selection always), we draw
// the selection chip ourselves with a button + conditional background.

private struct MacSidebarRow: View {

    let title: String
    let systemImage: String
    let isSelected: Bool
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.body)
                    .frame(width: 20, height: 20, alignment: .center)
                    .foregroundStyle(isSelected ? Color.white : Color.primary)

                Text(LocalizedStringKey(title))
                    .font(.body)
                    .foregroundStyle(isSelected ? Color.white : Color.primary)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(background)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(LocalizedStringKey(title))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var background: Color {
        if isSelected {
            return Color.brandAccent
        }
        if hovering {
            return Color.primary.opacity(0.06)
        }
        return Color.clear
    }
}

// MARK: - Sidebar brand header

private struct MacSidebarBrand: View {
    let skillCount: Int

    var body: some View {
        HStack(spacing: 10) {
            Image("AppLogo")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 34, height: 34)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text("Prompt Mint")
                    .font(.headline)
                    .foregroundStyle(.primary)
                // Uses the standardized "5,500+" claim rather than the exact
                // count. Interpolating `skillCount.formatted()` produced the key
                // "%@ prompts", which does not exist in the catalogue — so the
                // noun stayed English while the number rendered Arabic-Indic.
                Text("5,500+ AI Prompts")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Prompt Mint, \(skillCount) prompts")
    }
}

// MARK: - Account menu (toolbar)

private struct MacAccountMenu: View {

    @AppStorage(AppStorageKey.signedInUserName) private var signedInUserName: String = ""
    @AppStorage(AppStorageKey.signedInUserID)   private var signedInUserID: String   = ""

    @ObservedObject private var nav = MacNav.shared

    private var isSignedIn: Bool { !signedInUserID.isEmpty }

    var body: some View {
        Menu {
            if isSignedIn {
                Label(signedInUserName.isEmpty ? "Signed in" : signedInUserName,
                      systemImage: "person.crop.circle.fill")
                Divider()
            }
            Button {
                nav.go(.settings)
            } label: {
                Label("Settings…", systemImage: "gearshape")
            }
            .keyboardShortcut(",", modifiers: .command)
        } label: {
            Image(systemName: isSignedIn ? "person.crop.circle.fill" : "person.crop.circle")
                .symbolRenderingMode(.hierarchical)
        }
        .menuStyle(.borderlessButton)
        .help(isSignedIn ? "Signed in as \(signedInUserName)" : "Account")
    }
}

// MARK: - Empty detail placeholder

private struct MacEmptyDetail: View {

    @Environment(SkillStore.self) private var store

    var body: some View {
        ZStack {
            MacBrandBackground()

            RadialGradient(
                colors: [
                    Color.brandAccent.opacity(0.12),
                    Color.brandAccent.opacity(0.02),
                    .clear
                ],
                center: .center,
                startRadius: 20,
                endRadius: 320
            )
            .blur(radius: 24)
            .allowsHitTesting(false)

            VStack(spacing: 18) {
                Image("AppLogo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 96, height: 96)
                    .clipShape(.rect(cornerRadius: 22, style: .continuous))
                    .shadow(color: .black.opacity(0.25), radius: 14, y: 7)
                    .accessibilityHidden(true)

                VStack(spacing: 6) {
                    Text("Select a prompt to begin")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.primary)

                    Text("Browse \(store.skills.count.formatted()) prompts in the sidebar,\nor press ⌘F to search.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                Button {
                    MacNav.shared.go(.search)
                } label: {
                    Label("Search…", systemImage: "magnifyingglass")
                        .font(.body.weight(.medium))
                        .padding(.horizontal, 6)
                }
                .controlSize(.large)
                .tint(.brandAccent)
                .keyboardShortcut("f", modifiers: .command)
                .padding(.top, 4)
            }
            .frame(maxWidth: 400)
            .padding(40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Shared desktop background

struct MacBrandBackground: View {
    var body: some View {
        Color(nsColor: .windowBackgroundColor)
            .ignoresSafeArea()
    }
}

// MARK: - Hero page header

/// Large, in-content page header. Drops into the top of Favorites /
/// Categories / Search so the user sees a real "title screen" instead of
/// relying on the tiny `navigationTitle` text in the toolbar.
struct MacPageHeader: View {
    let icon: String
    let title: String
    let subtitle: String
    var tint: Color = .brandAccent

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                Circle()
                    .fill(tint.opacity(0.16))
                    .frame(width: 46, height: 46)
                Image(systemName: icon)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(tint)
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(.title, design: .default, weight: .bold))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 14)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Card-style row for content lists

/// Card-style skill row used in Favorites + Search results. More breathing
/// room than the iOS row, glass surface, and a hover lift on desktop.
struct MacSkillCardRow: View {

    let skill: Skill
    var trailing: AnyView? = nil

    @State private var hovering = false

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.brandAccent.opacity(0.16))
                    .frame(width: 38, height: 38)
                Image(systemName: SkillCategory.icon(for: skill.category))
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.tint)
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(skill.title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(skill.category)
                        .font(.caption2.weight(.semibold))
                        .ltrTracking(0.4)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(.regularMaterial, in: .capsule)
                        .overlay(Capsule().stroke(Color.secondary.opacity(0.15)))
                }
                Text(skill.description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }

            Spacer(minLength: 8)

            if let trailing {
                trailing
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(.regularMaterial)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(hovering ? Color.brandAccent.opacity(0.6) : Color.secondary.opacity(0.12),
                        lineWidth: hovering ? 1.5 : 1)
        )
        .shadow(color: .black.opacity(hovering ? 0.18 : 0), radius: hovering ? 10 : 0, y: hovering ? 4 : 0)
        .animation(.easeOut(duration: 0.15), value: hovering)
        .onHover { hovering = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(skill.title). \(skill.category). \(skill.description)")
    }
}
