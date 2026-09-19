import SwiftUI
import SwiftData
import UIKit

@main
struct ClaudeSkillsApp: App {

    /// Build the model container. CloudKit sync is enabled in `iCloudEnabled`
    /// once the user has registered the iCloud container in the Developer
    /// portal and added the corresponding identifier to `ClaudeSkills.entitlements`.
    /// Until then we run a local-only store so the app works on any signed
    /// build without provisioning gymnastics. The `try?` plus local
    /// fallback ensures the app never crashes at launch.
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
            ContentView()
                .modelContainer(modelContainer)
                // Mac/Catalyst window minimum — never applied on iPhone or
                // iPad because their windows are not user-resizable, so we
                // wrap it in a conditional to keep iPhone layouts intact.
                .modifier(MacWindowMin())
        }
        .commands {
            // Replace the New menu (irrelevant for this app)
            CommandGroup(replacing: .newItem) {}

            // Sidebar navigation
            CommandGroup(after: .sidebar) {
                Divider()
                Button("Go to Home") {
                    postNavigate("home")
                }
                .keyboardShortcut("1", modifiers: .command)

                Button("Go to Categories") {
                    postNavigate("categories")
                }
                .keyboardShortcut("2", modifiers: .command)

                Button("Go to Favorites") {
                    postNavigate("favorites")
                }
                .keyboardShortcut("3", modifiers: .command)

                Button("Go to Search") {
                    postNavigate("search")
                }
                .keyboardShortcut("f", modifiers: .command)
                Divider()
            }

            // App menu — replaces standard Preferences
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") {
                    postNavigate("settings")
                }
                .keyboardShortcut(",", modifiers: .command)
            }

            // Help menu link
            CommandGroup(replacing: .help) {
                Link("Prompt Mint Help", destination: AppLinks.helpCenter)
                Link("Privacy Policy",     destination: AppLinks.privacyPolicy)
                Link("Terms of Use",       destination: AppLinks.termsOfUse)
                Link("Report a Bug",       destination: AppLinks.githubIssues)
            }
        }
    }

    private func postNavigate(_ destination: String) {
        NotificationCenter.default.post(name: .navigateToDestination, object: destination)
    }
}

extension Notification.Name {
    static let navigateToDestination = Notification.Name("ClaudeSkills.navigateToDestination")
}

// MARK: - Mac-only window minimum
//
// Designed-for-iPad-on-Mac builds expose `UIDevice.current.userInterfaceIdiom == .mac`.
// On real iPhones and iPads, this is `.phone` or `.pad` and the modifier is a no-op,
// so iPhone layouts get the full screen width instead of being forced to >= 760pt.

private struct MacWindowMin: ViewModifier {
    func body(content: Content) -> some View {
        #if targetEnvironment(macCatalyst)
        content.frame(minWidth: 760, minHeight: 520)
        #else
        if UIDevice.current.userInterfaceIdiom == .mac {
            content.frame(minWidth: 760, minHeight: 520)
        } else {
            content
        }
        #endif
    }
}
