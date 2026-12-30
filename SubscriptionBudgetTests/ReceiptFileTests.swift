import XCTest
@testable import SubscriptionBudget

@MainActor
final class ReceiptFileTests: XCTestCase {
    func testFilesAreNamedAfterTheDayAndTheTitle() throws {
        let expenses = try [
            expense("장보기", photo: Data([1])),
            expense("점심", photo: nil),
            expense("장보기", photo: Data([2])),
            expense("KTX 서울/부산", photo: Data([3]))
        ]
        let files = ReceiptFile.files(of: expenses, calendar: calendar)
        XCTAssertEqual(
            files.map(\.name),
            ["2026-12-05 장보기", "2026-12-05 장보기 (2)", "2026-12-05 KTX 서울-부산"]
        )
        XCTAssertEqual(files.map(\.photo), [Data([1]), Data([2]), Data([3])])
    }

    func testAPhotoWithoutATitleStillHasAName() throws {
        let file = ReceiptFile(title: "  ", spentAt: try day(), photo: Data([1]), calendar: calendar)
        XCTAssertEqual(file.name, "2026-12-05 영수증")
    }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .gmt
        return calendar
    }

    private func day() throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: 1)))
    }

    private func expense(_ title: String, photo: Data?) throws -> Expense {
        let expense = Expense(
            title: title, money: .zero(.krw), spentAt: try day(), timeZone: calendar.timeZone
        )
        expense.receipt = photo
        return expense
    }
}
