import SwiftUI
import SwiftData
import AppKit

@main
struct ClaudeSkillsMacApp: App {

    private static let iCloudEnabled = true

    init() {
        // Install the foreground observer before any usage event: a pending
        // review request can carry over from a previous session.
        ReviewPrompter.bootstrap()
    }

    private let modelContainer: ModelContainer = {
        let schema = Schema([Favorite.self, SkillUsage.self])

        if Self.iCloudEnabled {
            let cloudConfig = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: false,
                cloudKitDatabase: .automatic
            )
            if let container = try? ModelContainer(for: schema, configurations: cloudConfig) {
                return container
            }
        }

        let localConfig = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitDatabase: .none
        )

        do {
            return try ModelContainer(for: schema, configurations: localConfig)
        } catch {
            fatalError("Failed to initialize ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            MacRootView()
                .modelContainer(modelContainer)
                .frame(minWidth: 980, minHeight: 620)
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified(showsTitle: true))
        .commands {
            CommandGroup(replacing: .newItem) {}

            CommandGroup(after: .sidebar) {
                Divider()
                Button("Go to Home") {
                    MacNav.shared.go(.home)
                }
                .keyboardShortcut("1", modifiers: .command)

                Button("Go to Categories") {
                    MacNav.shared.go(.categories)
                }
                .keyboardShortcut("2", modifiers: .command)

                Button("Go to Favorites") {
                    MacNav.shared.go(.favorites)
                }
                .keyboardShortcut("3", modifiers: .command)

                Button("Search…") {
                    MacNav.shared.go(.search)
                }
                .keyboardShortcut("f", modifiers: .command)
                Divider()
            }

            CommandGroup(replacing: .appSettings) {
                Button("Settings…") {
                    MacNav.shared.go(.settings)
                }
                .keyboardShortcut(",", modifiers: .command)
            }

            CommandGroup(replacing: .help) {
                Link("Prompt Mint Help", destination: AppLinks.helpCenter)
                Link("Privacy Policy",     destination: AppLinks.privacyPolicy)
                Link("Terms of Use",       destination: AppLinks.termsOfUse)
                Link("Report a Bug",       destination: AppLinks.githubIssues)
            }
        }

        Settings {
            MacSettingsView()
                .modelContainer(modelContainer)
                .environment(StoreManager.shared)
                .frame(minWidth: 560, idealWidth: 640, minHeight: 480, idealHeight: 560)
        }
    }
}

// MARK: - Mac navigation router

@MainActor
final class MacNav: ObservableObject {
    static let shared = MacNav()
    @Published var selection: MacDestination = .home
    @Published var pendingSkillID: String?

    private init() {}

    func go(_ dest: MacDestination) {
        selection = dest
    }

    func openSkill(id: String) {
        pendingSkillID = id
    }

    func consumeSkill() -> String? {
        let id = pendingSkillID
        pendingSkillID = nil
        return id
    }
}

enum MacDestination: String, Hashable, CaseIterable, Identifiable {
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
