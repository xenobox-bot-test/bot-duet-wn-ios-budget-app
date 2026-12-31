import SwiftUI
import WidgetKit

@main
struct BudgetWidgets: WidgetBundle {
    var body: some Widget {
        MonthWidget()
        AddExpenseWidget()
    }
}

struct AddExpenseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "addExpense", provider: AddExpenseProvider()) { _ in
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "plus")
                    .font(.title2.bold())
            }
            .accessibilityElement()
            .accessibilityLabel("지출 추가")
            .widgetURL(WidgetLink.addExpense)
            .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("지출 추가")
        .description("잠금 화면에서 바로 지출을 적어요.")
        .supportedFamilies([.accessoryCircular])
    }
}

struct AddExpenseEntry: TimelineEntry {
    let date: Date
}

struct AddExpenseProvider: TimelineProvider {
    func placeholder(in context: Context) -> AddExpenseEntry {
        AddExpenseEntry(date: .now)
    }

    func getSnapshot(in context: Context, completion: @escaping (AddExpenseEntry) -> Void) {
        completion(AddExpenseEntry(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AddExpenseEntry>) -> Void) {
        completion(Timeline(entries: [AddExpenseEntry(date: .now)], policy: .never))
    }
}

struct MonthWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSnapshot.kind, provider: MonthProvider()) { entry in
            MonthEntryView(entry: entry)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("이번 달 지출")
        .description("이번 달 합계와 남은 예산, 다음 결제를 보여 줘요.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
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
        switch family {
        case .accessoryRectangular, .accessoryInline:
            LockScreenMonthView(state: entry.state, isInline: family == .accessoryInline)
        default:
            MonthWidgetView(state: entry.state, isWide: family == .systemMedium)
        }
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
