import XCTest
@testable import SubscriptionBudget

final class TagSplitTests: XCTestCase {
    private let locale = Locale(identifier: "ko_KR")

    func testMessageListsWhatWasSpentAndEachShare() {
        let split = TagSplit(
            tag: "#여행",
            days: "2월 27일 ~ 3월 2일",
            totals: [won(121_000), Money(minorUnits: 1_000, currency: .usd)],
            categories: [
                TagSummary.CategoryTotal(category: .transport, totals: [won(90_000)]),
                TagSummary.CategoryTotal(
                    category: .food, totals: [won(31_000), Money(minorUnits: 1_000, currency: .usd)]
                )
            ],
            people: 3
        )
        XCTAssertEqual(split.shares, [won(40_334), Money(minorUnits: 334, currency: .usd)])
        XCTAssertEqual(
            split.text(categoryName: \.rawValue, locale: locale),
            """
            #여행 (2월 27일 ~ 3월 2일)
            합계: ₩121,000 + US$10.00
            transport: ₩90,000
            food: ₩31,000 + US$10.00

            3명이 ₩40,334 + US$3.34씩 내면 돼요.
            """
        )
    }

    func testOneCategoryIsNotRepeatedAndRefundsAreNotShared() {
        let split = TagSplit(
            tag: "#gym",
            days: "1월 1일",
            totals: [won(50_000), Money(minorUnits: -300, currency: .usd)],
            categories: [TagSummary.CategoryTotal(category: .health, totals: [won(50_000)])],
            people: 2
        )
        XCTAssertEqual(split.shares, [won(25_000)])
        XCTAssertFalse(split.text(categoryName: \.rawValue, locale: locale).contains("health"))
    }

    private func won(_ amount: Int) -> Money {
        Money(minorUnits: amount, currency: .krw)
    }
}
