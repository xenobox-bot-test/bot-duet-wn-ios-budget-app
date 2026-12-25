import XCTest
@testable import SubscriptionBudget

final class CSVExportTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testEscapesSeparatorsQuotesAndLineBreaks() {
        let document = CSVDocument(header: ["a", "b"], rows: [["x,y", "say \"hi\""], ["1\r\n2", "plain"]])
        XCTAssertEqual(
            document.text,
            "a,b\r\n\"x,y\",\"say \"\"hi\"\"\"\r\n\"1\r\n2\",plain\r\n"
        )
    }

    func testNeutralizesSpreadsheetFormulas() {
        let document = CSVDocument(header: ["a"], rows: [["=SUM(A1)"], ["@x"], ["-1"], ["+1,2"]])
        XCTAssertEqual(document.text, "a\r\n'=SUM(A1)\r\n'@x\r\n'-1\r\n\"'+1,2\"\r\n")
    }

    func testDataStartsWithByteOrderMarkForKoreanText() {
        let data = CSVDocument(header: ["이름"], rows: []).data
        XCTAssertEqual(Array(data.prefix(3)), [0xEF, 0xBB, 0xBF])
        XCTAssertEqual(String(decoding: data.dropFirst(3), as: UTF8.self), "이름\r\n")
    }

    func testExpensesAreSortedAndUseLocalDay() throws {
        let ids = [UUID(), UUID()]
        let rows = [
            ExpenseExportRow(
                id: ids[0],
                date: try date(2026, 12, 25).addingTimeInterval(60),
                title: "Book",
                category: .productivity,
                money: Money(minorUnits: 123_450, currency: .usd),
                note: ""
            ),
            ExpenseExportRow(
                id: ids[1],
                date: try date(2026, 12, 1),
                title: "점심",
                category: .food,
                money: Money(minorUnits: 12_000, currency: .krw),
                note: "팀, 회식"
            )
        ]
        XCTAssertEqual(
            CSVExporter(calendar: calendar).expenses(rows).text,
            "date,title,category,amount,currency,note,id\r\n"
                + "2026-12-01,점심,food,12000,KRW,\"팀, 회식\",\(ids[1].uuidString)\r\n"
                + "2026-12-25,Book,productivity,1234.50,USD,,\(ids[0].uuidString)\r\n"
        )
    }

    func testDatesStayGregorianForOtherCalendars() throws {
        var buddhist = Calendar(identifier: .buddhist)
        buddhist.timeZone = calendar.timeZone
        let row = SubscriptionExportRow(
            name: "Cloud",
            category: .productivity,
            money: Money(minorUnits: 999, currency: .usd),
            cycle: .yearly,
            startedAt: try date(2026, 1, 2),
            nextRenewalAt: try date(2027, 1, 2),
            isActive: false
        )
        XCTAssertEqual(
            CSVExporter(calendar: buddhist).subscriptions([row]).rows,
            [["Cloud", "productivity", "9.99", "USD", "yearly", "2026-01-02", "2027-01-02", "false"]]
        )
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }
}
