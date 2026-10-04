import XCTest

/// End-to-end check against the real on-disk store: log a workout, kill the app, relaunch.
@MainActor
final class PersistenceUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func openWorkoutTab(_ app: XCUIApplication) {
        app.tabBars.buttons["운동"].tap()
    }

    /// Sessions that were logged by this test have exactly one set ("1 세트").
    private func loggedSessionCount(_ app: XCUIApplication) -> Int {
        app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", ", 1 세트")).count
    }

    private func activeWorkoutLink(_ app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "진행 중인 운동")).firstMatch
    }

    private func logOneSet(_ app: XCUIApplication) {
        app.buttons["빈 운동 시작"].tap()
        activeWorkoutLink(app).tap()
        app.buttons["운동 추가"].tap()
        app.buttons["Bench Press"].tap()
        app.buttons["세트 추가"].tap()
        app.buttons["저장"].tap()
    }

    func testFinishedAndInProgressWorkoutsSurviveRelaunch() {
        let app = XCUIApplication()
        app.launch()
        openWorkoutTab(app)
        if activeWorkoutLink(app).exists {   // leftover from an earlier run
            activeWorkoutLink(app).tap()
            app.buttons["취소"].tap()
        }
        let before = loggedSessionCount(app)

        // 1) Log a set and finish -> becomes a history session.
        logOneSet(app)
        app.buttons["완료"].tap()
        XCTAssertEqual(loggedSessionCount(app), before + 1)

        // 2) Relaunch: the finished session is still there (no duplicate seed either).
        app.terminate()
        app.launch()
        openWorkoutTab(app)
        XCTAssertEqual(loggedSessionCount(app), before + 1)

        // 3) Start another workout, log a set, leave it in progress, relaunch.
        logOneSet(app)
        app.terminate()
        app.launch()
        openWorkoutTab(app)
        XCTAssertTrue(activeWorkoutLink(app).waitForExistence(timeout: 5))
        activeWorkoutLink(app).tap()
        XCTAssertTrue(app.staticTexts["Bench Press"].waitForExistence(timeout: 5))

        // Clean up so repeated runs start from the same state.
        app.buttons["취소"].tap()
        XCTAssertEqual(loggedSessionCount(app), before + 1)
    }
}
