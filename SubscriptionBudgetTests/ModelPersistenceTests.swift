import SwiftData
import XCTest
@testable import SubscriptionBudget

@MainActor
final class ModelPersistenceTests: XCTestCase {
    func testExpenseRoundTrip() throws {
        let container = try makeContainer()
        let spentAt = Date(timeIntervalSince1970: 1_798_000_000)
        container.mainContext.insert(
            Expense(
                title: "점심",
                money: Money(minorUnits: 12_000, currency: .krw),
                spentAt: spentAt,
                category: .food
            )
        )
        try container.mainContext.save()

        let context = ModelContext(container)
        let saved = try XCTUnwrap(context.fetch(FetchDescriptor<Expense>()).first)
        XCTAssertEqual(saved.title, "점심")
        XCTAssertEqual(saved.category, .food)
        XCTAssertEqual(
            try saved.datedAmount(),
            DatedAmount(money: Money(minorUnits: 12_000, currency: .krw), date: spentAt)
        )
    }

    func testSubscriptionRoundTrip() throws {
        let container = try makeContainer()
        let startedAt = Date(timeIntervalSince1970: 1_766_600_000)
        let nextRenewalAt = Date(timeIntervalSince1970: 1_798_136_000)
        container.mainContext.insert(
            RecurringSubscription(
                name: "Cloud",
                money: Money(minorUnits: 9_999, currency: .usd),
                billingCycle: .yearly,
                startedAt: startedAt,
                nextRenewalAt: nextRenewalAt,
                category: .productivity
            )
        )
        try container.mainContext.save()

        let context = ModelContext(container)
        let saved = try XCTUnwrap(context.fetch(FetchDescriptor<RecurringSubscription>()).first)
        XCTAssertEqual(saved.startedAt, startedAt)
        XCTAssertEqual(saved.nextRenewalAt, nextRenewalAt)
        XCTAssertTrue(saved.isActive)
        XCTAssertEqual(
            try saved.charge(),
            RecurringCharge(money: Money(minorUnits: 9_999, currency: .usd), cycle: .yearly)
        )
    }

    func testUnsupportedStoredCurrencyThrows() throws {
        let container = try makeContainer()
        let expense = Expense(title: "?", money: .zero(.krw), spentAt: .now)
        container.mainContext.insert(expense)
        expense.currencyCode = "XXX"
        XCTAssertThrowsError(try expense.money()) { error in
            XCTAssertEqual(error as? ModelValueError, .unsupportedCurrency("XXX"))
        }
    }

    func testUnsupportedStoredBillingCycleThrows() throws {
        let container = try makeContainer()
        let subscription = RecurringSubscription(
            name: "?",
            money: .zero(.krw),
            billingCycle: .monthly,
            startedAt: .now,
            nextRenewalAt: .now
        )
        container.mainContext.insert(subscription)
        subscription.billingCycleCode = "weekly"
        XCTAssertThrowsError(try subscription.charge()) { error in
            XCTAssertEqual(error as? ModelValueError, .unsupportedBillingCycle("weekly"))
        }
    }

    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: Expense.self, RecurringSubscription.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }
}
