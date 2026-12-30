import SwiftUI
import WidgetKit

@main
struct MonthWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSnapshot.kind, provider: MonthProvider()) { entry in
            MonthEntryView(entry: entry)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("이번 달 지출")
        .description("이번 달 합계와 다음 결제를 보여 줘요.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct MonthEntry: TimelineEntry {
    let date: Date
    let state: WidgetState
}

struct MonthEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: MonthEntry

    var body: some View {
        MonthWidgetView(state: entry.state, isWide: family == .systemMedium)
    }
}

struct MonthProvider: TimelineProvider {
    func placeholder(in context: Context) -> MonthEntry {
        MonthEntry(date: .now, state: Self.example)
    }

    func getSnapshot(in context: Context, completion: @escaping (MonthEntry) -> Void) {
        completion(context.isPreview ? MonthEntry(date: .now, state: Self.example) : entry(at: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<MonthEntry>) -> Void) {
        let dates = WidgetState.changeDates(after: .now, calendar: .current)
        completion(Timeline(entries: dates.map { entry(at: $0) }, policy: .atEnd))
    }

    private func entry(at date: Date) -> MonthEntry {
        let snapshot = WidgetSnapshot(savedIn: WidgetSnapshot.shared)
        return MonthEntry(date: date, state: WidgetState(snapshot: snapshot, at: date, calendar: .current))
    }

    private static let example = WidgetState.shown(
        total: "₩420,000",
        budget: "예산 ₩80,000 남음",
        payments: [WidgetState.Upcoming(name: "음악", amount: "₩10,900", distance: "내일")]
    )
}
