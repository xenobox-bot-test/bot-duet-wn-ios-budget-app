import SwiftData
import XCTest
@testable import SubscriptionBudget

@MainActor
final class ManyRecordsTests: XCTestCase {
    func testManyRecordsStayResponsive() throws {
        let seoul = try calendar("Asia/Seoul")
        let losAngeles = try calendar("America/Los_Angeles")
        let container = try AppStore.openInMemory()
        let context = container.mainContext
        let now = Date.now
        let categories = SpendingCategory.allCases
        for index in 0..<5_000 {
            context.insert(
                Expense(
                    title: "지출 \(index)",
                    money: Money(minorUnits: 1_000 + index, currency: index % 9 == 0 ? .usd : .krw),
                    spentAt: now.addingTimeInterval(-Double(index) * 12_600),
                    category: categories[index % categories.count],
                    note: "메모 \(index % 50)",
                    timeZone: seoul.timeZone
                )
            )
        }
        for index in 0..<300 {
            context.insert(
                RecurringSubscription(
                    name: "구독 \(index)",
                    money: Money(minorUnits: 5_000 + index, currency: .krw),
                    billingCycle: index % 5 == 0 ? .yearly : .monthly,
                    startedAt: now.addingTimeInterval(-Double(index) * 200_000),
                    nextRenewalAt: now,
                    category: categories[index % categories.count],
                    timeZone: seoul.timeZone
                )
            )
        }
        try context.save()

        var expenses: [Expense] = []
        var subscriptions: [RecurringSubscription] = []
        try measure("fetch") {
            let fresh = ModelContext(container)
            _ = try fresh.fetch(FetchDescriptor<Expense>()).map(\.title)
        }
        expenses = try context.fetch(FetchDescriptor<Expense>())
        subscriptions = try context.fetch(FetchDescriptor<RecurringSubscription>())
        for (name, calendar) in [("home", seoul), ("abroad", losAngeles)] {
            try measure("\(name) summary") {
                let plan = MonthlyPlan(
                    subscriptions: try subscriptions.map { try $0.planned(in: calendar) },
                    monthOf: now,
                    calendar: calendar
                )
                let monthly = expenses.filter {
                    calendar.isDate($0.spentDate(in: calendar), equalTo: now, toGranularity: .month)
                }
                _ = try MonthlySummary(
                    expenses: monthly.map { SpendingItem(category: $0.category, money: try $0.money()) },
                    subscriptions: plan.payments.map {
                        SpendingItem(category: $0.category, money: $0.money)
                    },
                    limits: []
                )
            }
            try measure("\(name) trend") {
                _ = try SpendingTrend(
                    expenses: expenses,
                    subscriptions: subscriptions,
                    endingAt: now,
                    calendar: calendar
                )
            }
            try measure("\(name) expense search") {
                _ = RecordFilter(query: "메모 4").expenses(in: expenses)
            }
            try measure("\(name) expense sections") {
                _ = MonthSection.group(expenses, by: { $0.spentDate(in: calendar) }, calendar: calendar)
            }
            try measure("\(name) expense csv rows") {
                _ = try expenses.map { try $0.exportRow(calendar: calendar) }
            }
            let csv = try CSVExporter(calendar: calendar)
                .expenses(expenses.map { try $0.exportRow(calendar: calendar) })
                .data
            try measure("\(name) expense csv import") {
                let file = try ExpenseImport(CSVDocument(parsing: csv), calendar: calendar)
                let plan = try ExpenseStore(context: context).plan(for: file, calendar: calendar)
                XCTAssertEqual(file.rows.count, expenses.count)
                XCTAssertEqual(plan.unchangedCount, expenses.count)
            }
            try measure("\(name) subscription list") {
                _ = subscriptions.map { $0.upcomingRenewal(onOrAfter: now, calendar: calendar) }.sorted()
            }
            try measure("\(name) subscription csv rows") {
                _ = try subscriptions.map { try $0.exportRow(today: now, calendar: calendar) }
            }
            let plan = MonthlyPlan(
                subscriptions: try subscriptions.map { try $0.planned(in: calendar) },
                monthOf: now,
                calendar: calendar
            )
            try measure("\(name) calendar days") {
                _ = MonthGrid.cells(monthOf: now, calendar: calendar).compactMap { $0 }.map {
                    plan.payments(on: $0, calendar: calendar).count
                }
            }
        }
    }

    private func measure(_ name: String, _ work: () throws -> Void) rethrows {
        let clock = ContinuousClock()
        let durations = try (0..<3).map { _ in try clock.measure(work) }
        let fastest = durations.min() ?? .zero
        print("MEASURE \(name): \(fastest)")
        XCTAssertLessThan(fastest, .seconds(1), name)
    }

    private func calendar(_ identifier: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: identifier))
        return calendar
    }
}
