import XCTest

/// Launch time and scrolling smoothness with demo data (40 days of workouts). Simulator numbers
/// are for comparison between builds, not absolute device numbers.
final class PerformanceUITests: XCTestCase {
    func testLaunchTime() {
        let options = XCTMeasureOptions()
        options.iterationCount = 3
        measure(metrics: [XCTApplicationLaunchMetric()], options: options) {
            let app = XCUIApplication()
            app.launchEnvironment = ["PG_DEMO": "1"]
            app.launch()
        }
    }

    /// The simulator's own Settings app, as a yardstick for what launch costs on this machine.
    func testBaselineLaunchOfSystemSettings() {
        let options = XCTMeasureOptions()
        options.iterationCount = 3
        measure(metrics: [XCTApplicationLaunchMetric()], options: options) {
            XCUIApplication(bundleIdentifier: "com.apple.Preferences").launch()
        }
    }

    /// Scrolls each tab top to bottom and back, measuring hitches while decelerating.
    func testTabScrolling() {
        let app = XCUIApplication()
        app.launchEnvironment = ["PG_DEMO": "1"]
        app.launch()
        let options = XCTMeasureOptions()
        options.iterationCount = 3
        measure(metrics: [XCTOSSignpostMetric.scrollDecelerationMetric, XCTOSSignpostMetric.scrollDraggingMetric], options: options) {
            for tab in ["tab.home", "tab.insight", "tab.mypage"] {
                app.buttons[tab].tap()
                let scroll = app.scrollViews.firstMatch
                scroll.swipeUp(velocity: .fast)
                scroll.swipeUp(velocity: .fast)
                scroll.swipeDown(velocity: .fast)
                scroll.swipeDown(velocity: .fast)
            }
        }
    }

    private func dayLabel(daysAgo: Int) -> String {
        let day = Calendar.current.date(byAdding: .day, value: -daysAgo, to: .now) ?? .now
        return day.formatted(Date.FormatStyle(locale: Locale(identifier: "ko_KR")).month().day())
    }

    /// Opening a calendar day's record sheet and closing it again, measured as animation hitches.
    @available(iOS 26.0, *)
    @MainActor
    func testDaySheetHitches() {
        let app = XCUIApplication()
        app.launchEnvironment = ["PG_DEMO": "1"]
        app.launch()
        let day = app.buttons[dayLabel(daysAgo: 3)]
        XCTAssertTrue(day.waitForExistence(timeout: 8))
        let options = XCTMeasureOptions()
        options.iterationCount = 5
        measure(metrics: [XCTHitchMetric(application: app)], options: options) {
            day.tap()
            XCTAssertTrue(app.buttons["공유 카드"].waitForExistence(timeout: 5))
            app.swipeDown(velocity: .fast)
            XCTAssertTrue(day.waitForExistence(timeout: 5))
        }
    }

    /// Switching between the four tabs.
    @MainActor
    func testDaySheetOpens() {
        let app = XCUIApplication()
        app.launchEnvironment = ["PG_DEMO": "1"]
        app.launch()
        let day = app.buttons[dayLabel(daysAgo: 3)]
        XCTAssertTrue(day.waitForExistence(timeout: 8))
        day.tap()
        XCTAssertTrue(app.buttons["공유 카드"].waitForExistence(timeout: 5))
    }

    @available(iOS 26.0, *)
    @MainActor
    func testTabSwitchHitches() {
        let app = XCUIApplication()
        app.launchEnvironment = ["PG_DEMO": "1"]
        app.launch()
        XCTAssertTrue(app.buttons["tab.home"].waitForExistence(timeout: 8))
        let options = XCTMeasureOptions()
        options.iterationCount = 5
        measure(metrics: [XCTHitchMetric(application: app)], options: options) {
            for tab in ["tab.routine", "tab.insight", "tab.mypage", "tab.home"] { app.buttons[tab].tap() }
        }
    }
}
