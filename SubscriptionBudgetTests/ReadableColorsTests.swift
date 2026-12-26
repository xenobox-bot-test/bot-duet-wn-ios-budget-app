import SwiftUI
import XCTest
@testable import SubscriptionBudget

@MainActor
final class ReadableColorsTests: XCTestCase {
    func testTextColorsHaveEnoughContrastInBothModes() {
        for scheme in [ColorScheme.light, .dark] {
            XCTAssertGreaterThan(contrast(.primary, on: .chosen, in: scheme), 4.5)
            XCTAssertGreaterThan(contrast(.supporting, on: .chosen, in: scheme), 4.5)
            XCTAssertGreaterThan(contrast(.chosenEdge, on: .chosen, in: scheme), 4.5)
            for background in [UIColor.systemGroupedBackground, .secondarySystemGroupedBackground] {
                let base = Color(uiColor: background)
                XCTAssertGreaterThan(contrast(.supporting, on: base, in: scheme), 4.5)
                XCTAssertGreaterThan(contrast(.warning, on: base, in: scheme), 4.5)
            }
            let card = Color(uiColor: .secondarySystemGroupedBackground)
            for series in [Color.expenseSeries, .subscriptionSeries] {
                XCTAssertGreaterThan(contrast(series, on: card, in: scheme), 3)
            }
            for badge in [BadgeColors.near, .exceeded] {
                XCTAssertGreaterThan(contrast(badge.text, on: badge.background, in: scheme), 4.5)
            }
        }
    }

    private func contrast(_ text: Color, on background: Color, in scheme: ColorScheme) -> Double {
        var environment = EnvironmentValues()
        environment.colorScheme = scheme
        let under = background.resolve(in: environment)
        let over = text.resolve(in: environment)
        let alpha = Double(over.opacity)
        func mix(_ top: Float, _ bottom: Float) -> Double {
            let value = Double(top) * alpha + Double(bottom) * (1 - alpha)
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        func luminance(_ red: Double, _ green: Double, _ blue: Double) -> Double {
            0.2126 * red + 0.7152 * green + 0.0722 * blue
        }
        let first = luminance(
            mix(over.red, under.red), mix(over.green, under.green), mix(over.blue, under.blue)
        )
        let second = luminance(
            mix(under.red, under.red), mix(under.green, under.green), mix(under.blue, under.blue)
        )
        return (max(first, second) + 0.05) / (min(first, second) + 0.05)
    }
}
