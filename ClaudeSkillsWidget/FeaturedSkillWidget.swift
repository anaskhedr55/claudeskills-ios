import WidgetKit
import SwiftUI
import AppIntents

// MARK: - Timeline provider

struct FeaturedSkillTimelineProvider: TimelineProvider {

    func placeholder(in context: Context) -> FeaturedSkillEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping (FeaturedSkillEntry) -> Void) {
        completion(.from(snapshot: AppGroupSnapshot.read(), at: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FeaturedSkillEntry>) -> Void) {
        // Generate one entry per day so the featured pick rotates daily
        // without burning timeline budget.
        let snapshot = AppGroupSnapshot.read()
        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: .now)
        var entries: [FeaturedSkillEntry] = []
        for dayOffset in 0..<5 {
            guard let date = calendar.date(byAdding: .day, value: dayOffset, to: startOfToday) else { continue }
            entries.append(.from(snapshot: snapshot, at: date))
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

// MARK: - Entry

struct FeaturedSkillEntry: TimelineEntry {
    let date: Date
    let skill: SkillSnapshot?

    static let placeholder = FeaturedSkillEntry(
        date: .now,
        skill: SkillSnapshot(
            id: "placeholder",
            title: "Cold Outreach Email",
            category: "Email",
            description: "Write a personalized cold outreach email…",
            promptPreview: ""
        )
    )

    static func from(snapshot: AppSnapshot?, at date: Date) -> Self {
        guard let pool = snapshot?.featured, !pool.isEmpty else {
            return FeaturedSkillEntry(date: date, skill: nil)
        }
        let day = Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 1
        let pick = pool[day % pool.count]
        return FeaturedSkillEntry(date: date, skill: pick)
    }
}

// MARK: - Widget

struct FeaturedSkillWidget: Widget {
    let kind = "FeaturedSkillWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FeaturedSkillTimelineProvider()) { entry in
            FeaturedSkillWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Featured Skill")
        .description("A handpicked Claude Skill, refreshed daily.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - View

struct FeaturedSkillWidgetView: View {

    let entry: FeaturedSkillEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let skill = entry.skill {
            Link(destination: DeepLink.skillURL(id: skill.id) ?? URL(string: "claudeskills://")!) {
                content(skill: skill)
            }
            .tint(.brandAccent)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: "sparkles")
                    .foregroundStyle(.tint)
                Text("Open Claude Skills")
                    .font(.headline)
                    .foregroundStyle(.primary)
                Spacer()
            }
            .tint(.brandAccent)
        }
    }

    @ViewBuilder
    private func content(skill: SkillSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .foregroundStyle(.tint)
                Text("Featured")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .tracking(0.3)
                Spacer()
            }
            .accessibilityHidden(true)

            Text(skill.category.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .tracking(0.4)

            Text(skill.title)
                .font(.headline)
                .foregroundStyle(.primary)
                .lineLimit(family == .systemSmall ? 3 : 2)
                .multilineTextAlignment(.leading)

            if family == .systemMedium {
                Text(skill.description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                Spacer(minLength: 4)

                Button(intent: CopyPromptIntent(skillID: skill.id)) {
                    Label("Copy", systemImage: "doc.on.doc")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.bordered)
                .tint(.brandAccent)
                .accessibilityLabel("Copy prompt for \(skill.title)")
            } else {
                Spacer(minLength: 0)
            }
        }
    }
}
