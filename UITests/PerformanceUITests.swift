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
}
