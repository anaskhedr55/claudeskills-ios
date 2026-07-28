import SwiftUI

// MARK: - Prompt Mint for Apple Watch
//
// Three screens: favourites → detail → send.
//
// The watch deliberately does NOT show full prompt text or offer a copy action.
// watchOS has no general pasteboard and no Claude app to hand off to, so the
// only useful thing the wrist can do is push a prompt to the iPhone, where the
// existing copy / Open in Claude flow already works.

@main
struct ClaudeSkillsWatchApp: App {

    @State private var store = WatchStore.shared

    var body: some Scene {
        WindowGroup {
            WatchFavoritesView()
                .environment(store)
        }
    }
}

// MARK: - Screen 1: Favourites

struct WatchFavoritesView: View {

    @Environment(WatchStore.self) private var store

    var body: some View {
        NavigationStack {
            Group {
                if store.favorites.isEmpty {
                    emptyState
                } else {
                    List {
                        ForEach(store.favorites) { prompt in
                            NavigationLink(value: prompt) {
                                row(prompt)
                            }
                        }
                    }
                    .listStyle(.carousel)
                }
            }
            .navigationTitle("Favorites")
            .navigationDestination(for: WatchPrompt.self) { prompt in
                WatchPromptDetailView(prompt: prompt)
            }
        }
    }

    private func row(_ prompt: WatchPrompt) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(prompt.title)
                .font(.body)
                .lineLimit(2)
            Text(prompt.category)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "heart")
                .font(.title2)
                .foregroundStyle(Color.watchAccent)
            Text("No favorites yet")
                .font(.headline)
            Text("Heart a prompt on your iPhone and it shows up here.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 8)
    }
}

// MARK: - Screen 2 + 3: Detail, then the sent state

struct WatchPromptDetailView: View {

    let prompt: WatchPrompt

    @Environment(WatchStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(prompt.title)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)

                Text(prompt.summary)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                sendButton
                    .padding(.top, 4)

                if let outcome = store.lastOutcome {
                    outcomeLabel(outcome)
                }
            }
            .padding(.horizontal, 2)
        }
        .navigationTitle(prompt.category)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var sendButton: some View {
        Button {
            store.send(prompt)
        } label: {
            HStack(spacing: 5) {
                if store.sendInFlight {
                    ProgressView().controlSize(.mini)
                } else {
                    Image(systemName: "iphone")
                }
                Text("Send to iPhone")
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(.watchAccent)
        .disabled(store.sendInFlight)
    }

    @ViewBuilder
    private func outcomeLabel(_ outcome: WatchStore.SendOutcome) -> some View {
        switch outcome {
        case .delivered:
            statusRow("checkmark.circle.fill", "On your iPhone clipboard", .green)
        case .queued:
            statusRow("clock.fill", "Will send when iPhone is near", .orange)
        case .failed(let message):
            statusRow("exclamationmark.triangle.fill", message, .red)
        }
    }

    private func statusRow(_ symbol: String, _ text: String, _ tint: Color) -> some View {
        HStack(alignment: .top, spacing: 5) {
            Image(systemName: symbol)
                .foregroundStyle(tint)
            Text(text)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.caption2)
        .padding(.top, 2)
    }
}

// MARK: - Brand

extension Color {
    /// Matches `brandAccent` on iOS. Declared locally so the watch target has
    /// no dependency on the iOS asset catalog.
    static let watchAccent = Color(red: 0.91, green: 0.51, blue: 0.35)
}
