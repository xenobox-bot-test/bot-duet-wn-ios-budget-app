import XCTest

extension XCUIElement {
    func appears(within timeout: TimeInterval) -> Bool {
        exists || waitForExistence(timeout: timeout)
    }

    func disappears(within timeout: TimeInterval) -> Bool {
        !exists || waitForNonExistence(timeout: timeout)
    }

    func shows(_ text: String, within timeout: TimeInterval) -> Bool {
        if value as? String == text { return true }
        let isShown = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value == %@", text), object: self
        )
        return XCTWaiter().wait(for: [isShown], timeout: timeout) == .completed
    }
}

extension XCUIApplication {
    func canTap(_ element: XCUIElement) -> Bool {
        guard element.exists, element.isHittable, !isUnderTheTitle(element) else { return false }
        let keyboard = keyboards.firstMatch
        if keyboard.exists, element.frame.maxY > keyboard.frame.minY { return false }
        let bar = tabBars.firstMatch
        let tab = bar.buttons.firstMatch
        guard bar.exists, tab.exists, tab.isHittable else { return true }
        return element.frame.midY < bar.frame.minY - 10
    }

    func isUnderTheTitle(_ element: XCUIElement) -> Bool {
        let title = navigationBars.firstMatch
        guard title.exists else { return false }
        let bar = title.frame, frame = element.frame
        return frame.minY < bar.minY && frame.midY < bar.maxY
    }
}
