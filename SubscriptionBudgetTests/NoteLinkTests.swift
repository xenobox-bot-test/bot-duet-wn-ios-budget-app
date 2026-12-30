import XCTest
@testable import SubscriptionBudget

final class NoteLinkTests: XCTestCase {
    func testAddressesAreFoundInsideSentences() {
        let addresses = [
            "해지는 netflix.com/cancel에서": "https://netflix.com/cancel",
            "https://netflix.com에서 해지": "https://netflix.com",
            "고객센터:www.coupang.com": "https://www.coupang.com",
            "해지:https://a.co.kr/x?y=1&z=2, 다음 달": "https://a.co.kr/x?y=1&z=2",
            "naver.com.": "https://naver.com",
            "http://example.com:8080/a": "http://example.com:8080/a",
            "(https://ko.wikipedia.org/wiki/가계부)":
                "https://ko.wikipedia.org/wiki/%EA%B0%80%EA%B3%84%EB%B6%80",
            "https://en.wikipedia.org/wiki/Swift_(bird).": "https://en.wikipedia.org/wiki/Swift_(bird)",
            "(netflix.com/cancel)에서": "https://netflix.com/cancel"
        ]
        for (note, address) in addresses {
            XCTAssertEqual(NoteLink.all(in: note).map(\.url.absoluteString), [address], note)
        }
    }

    func testOtherTextIsNotAnAddress() {
        let notes = [
            "", "점심", "1.5배", "node.js", "report.pdf", "invoice.com.pdf", "me@example.com",
            "https://bank.com@example.com", "https://bank.com:80@example.com", "ftp://example.com",
            "http://192.168.0.1/", "javascript:alert(1)"
        ]
        for note in notes {
            XCTAssertEqual(NoteLink.all(in: note), [], note)
        }
    }

    func testNameShowsWhereTheLinkGoes() throws {
        let links = NoteLink.all(in: "www.Netflix.com/Cancel?a=1\nnetflix.com,apple.com/ netflix.com")
        XCTAssertEqual(links.map(\.host), ["netflix.com", "netflix.com", "apple.com"])
        XCTAssertEqual(links.map(\.path), ["/Cancel?a=1", "", ""])
    }

    func testLongNotesAreReadQuickly() {
        let note = String(repeating: "a.", count: 5_000) + String(repeating: "-a-", count: 5_000)
        let start = Date.now
        XCTAssertEqual(NoteLink.all(in: note), [])
        XCTAssertLessThan(Date.now.timeIntervalSince(start), 1)
    }
}
