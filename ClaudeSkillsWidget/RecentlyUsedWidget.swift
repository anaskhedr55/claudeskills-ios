import WidgetKit
import SwiftUI

// MARK: - Timeline provider

struct RecentlyUsedTimelineProvider: TimelineProvider {

    func placeholder(in context: Context) -> RecentlyUsedEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping (RecentlyUsedEntry) -> Void) {
        completion(.from(snapshot: AppGroupSnapshot.read()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<RecentlyUsedEntry>) -> Void) {
        let entry = RecentlyUsedEntry.from(snapshot: AppGroupSnapshot.read())
        // Reload at most every 15 min, but the app also calls
        // WidgetCenter.reloadAllTimelines() after each user action.
        let next = Date().addingTimeInterval(60 * 15)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

// MARK: - Entry

struct RecentlyUsedEntry: TimelineEntry {
    let date: Date
    let items: [SkillSnapshot]

    static let placeholder = RecentlyUsedEntry(
        date: .now,
        items: (0..<4).map { i in
            SkillSnapshot(
                id: "p\(i)",
                title: "Recent skill \(i + 1)",
                category: "Writing",
                description: "Recently opened",
                promptPreview: ""
            )
        }
    )

    static func from(snapshot: AppSnapshot?) -> Self {
        let recents = snapshot?.recents ?? []
        if recents.isEmpty {
            return RecentlyUsedEntry(
                date: .now,
                items: snapshot?.featured ?? []
            )
        }
        return RecentlyUsedEntry(date: .now, items: Array(recents.prefix(4)))
    }
}

// MARK: - Widget

struct RecentlyUsedWidget: Widget {
    let kind = "RecentlyUsedWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: RecentlyUsedTimelineProvider()) { entry in
            RecentlyUsedWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Recently Used")
        .description("Your most recently opened Claude Skills.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

// MARK: - View

struct RecentlyUsedWidgetView: View {
    let entry: RecentlyUsedEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "clock.arrow.circlepath")
                    .foregroundStyle(.tint)
                Text("Recently used")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .tracking(0.3)
                Spacer()
            }
            .accessibilityHidden(true)

            if entry.items.isEmpty {
                VStack {
                    Spacer()
                    Text("No recent skills yet.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                ForEach(entry.items.prefix(4)) { item in
                    Link(destination: DeepLink.skillURL(id: item.id) ?? URL(string: "claudeskills://")!) {
                        HStack(spacing: 10) {
                            Image(systemName: "doc.text")
                                .foregroundStyle(.tint)
                                .frame(width: 22)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.title)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Text(item.category)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                    .accessibilityLabel("\(item.title), \(item.category)")
                }
            }
            Spacer(minLength: 0)
        }
        .tint(.brandAccent)
    }
}
