import XCTest

extension XCTestCase {
    /// Swipes until `element` is on screen: up first, then back down if it was scrolled past.
    @MainActor
    @discardableResult
    func scrollTo(_ element: XCUIElement, in app: XCUIApplication, maxSwipes: Int = 6) -> XCUIElement {
        func visible() -> Bool { element.waitForExistence(timeout: 0.5) && element.isHittable }
        for _ in 0..<maxSwipes where !visible() { app.swipeUp() }
        for _ in 0..<maxSwipes where !visible() { app.swipeDown() }
        return element
    }

    /// Keeps a named screenshot in the test report.
    @MainActor
    func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
