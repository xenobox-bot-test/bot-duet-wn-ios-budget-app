import XCTest

extension XCUIElement {
    func appears(within timeout: TimeInterval) -> Bool {
        exists || waitForExistence(timeout: timeout)
    }

    func disappears(within timeout: TimeInterval) -> Bool {
        !exists || waitForNonExistence(timeout: timeout)
    }
}

extension XCUIApplication {
    func canTap(_ element: XCUIElement) -> Bool {
        guard element.exists, element.isHittable else { return false }
        let bar = tabBars.firstMatch
        let tab = bar.buttons.firstMatch
        guard bar.exists, tab.exists, tab.isHittable else { return true }
        return element.frame.midY < bar.frame.minY - 10
    }
}
