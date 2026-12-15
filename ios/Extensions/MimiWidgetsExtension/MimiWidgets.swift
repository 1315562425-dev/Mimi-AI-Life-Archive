import WidgetKit
import SwiftUI

struct MimiWidgetEntry: TimelineEntry {
    let date: Date
    let headline: String
    let subtitle: String
}

struct MimiWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> MimiWidgetEntry {
        MimiWidgetEntry(date: Date(), headline: "今日人生档案", subtitle: "记录真实生活的每一天")
    }

    func getSnapshot(in context: Context, completion: @escaping (MimiWidgetEntry) -> Void) {
        completion(placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<MimiWidgetEntry>) -> Void) {
        let entry = MimiWidgetEntry(date: Date(), headline: "今日人生记忆", subtitle: "打开咪咪 AI 人生档案记录此刻")
        let next = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date()
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

struct MimiHomeWidgetView: View {
    var entry: MimiWidgetEntry
    @Environment(\.widgetFamily) var family

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("咪咪人生档案", systemImage: "sparkles")
                .font(.caption2.bold())
                .foregroundStyle(.teal)
            Text(entry.headline)
                .font(.headline)
            if family != .accessoryCircular {
                Text(entry.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
    }
}

struct MimiLifeWidgets: Widget {
    let kind: String = "MimiLifeWidgets"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: MimiWidgetProvider()) { entry in
            MimiHomeWidgetView(entry: entry)
        }
        .configurationDisplayName("咪咪人生记忆")
        .description("展示今日回忆、历史上的今天与纪念日倒计时。")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}
