import XCTest

final class ScreenPixelsTests: XCTestCase {
    func testReadableTextPasses() throws {
        XCTAssertGreaterThan(try contrast(of: .black, on: .white), 15)
        XCTAssertGreaterThan(try contrast(of: .white, on: .black), 15)
        XCTAssertGreaterThan(try contrast(of: UIColor(white: 0.45, alpha: 1), on: .white), 4)
    }

    func testTextInTheBackgroundColorIsFound() throws {
        let darkCard = UIColor(white: 0.11, alpha: 1)
        XCTAssertLessThan(try contrast(of: .black, on: darkCard), 3)
        XCTAssertLessThan(try contrast(of: .white, on: UIColor(white: 0.95, alpha: 1)), 3)
        XCTAssertLessThan(try contrast(of: .clear, on: .white), 1.1)
    }

    func testOneFaintLineAmongReadableLinesIsFound() throws {
        XCTAssertLessThan(try contrast(of: .black, secondLine: UIColor(white: 0.8, alpha: 1), on: .white), 3)
    }

    func testCardBelowATitleIsNotTakenForText() throws {
        let darkCard = UIColor(white: 0.11, alpha: 1)
        XCTAssertGreaterThan(try contrast(of: .white, secondLine: .clear, on: .black, cardBelow: darkCard), 15)
        XCTAssertLessThan(try contrast(of: darkCard, secondLine: .clear, on: .black, cardBelow: darkCard), 3)
    }

    private func contrast(
        of color: UIColor,
        secondLine: UIColor? = nil,
        on background: UIColor,
        cardBelow: UIColor? = nil
    ) throws -> Double {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        let bounds = CGRect(x: 0, y: 0, width: 200, height: 60)
        let image = UIGraphicsImageRenderer(bounds: bounds, format: format).image { context in
            background.setFill()
            context.fill(bounds)
            if let cardBelow {
                cardBelow.setFill()
                UIBezierPath(
                    roundedRect: CGRect(x: 0, y: 40, width: 200, height: 60),
                    cornerRadius: 26
                ).fill()
            }
            for (color, y) in [(color, 5.0), (secondLine ?? color, 32.0)] {
                NSAttributedString(
                    string: "식비 ₩85,000",
                    attributes: [.font: UIFont.systemFont(ofSize: 14), .foregroundColor: color]
                ).draw(at: CGPoint(x: 10, y: y))
            }
        }
        return try XCTUnwrap(ScreenPixels(image)).weakestTextContrast(in: bounds)
    }
}
