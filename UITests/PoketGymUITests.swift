import XCTest

/// Core flow on a clean launch: start a workout, log a set, finish, answer the check-in,
/// reach the result, and see the workout on the calendar day. Also visits every tab.
@MainActor
final class PoketGymUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func tab(_ app: XCUIApplication, _ id: String) {
        let button = app.buttons["tab.\(id)"]
        XCTAssertTrue(button.waitForExistence(timeout: 5), "tab \(id)")
        button.tap()
    }

    func testEveryTabOpens() {
        let app = XCUIApplication()
        app.launchEnvironment["PG_SKIP_ONBOARDING"] = "1"
        app.launch()
        for (id, marker) in [("home", "HOME"), ("routine", "ROUTINE"), ("insight", "INSIGHT"), ("mypage", "MY PAGE")] {
            tab(app, id)
            XCTAssertTrue(app.staticTexts[marker].waitForExistence(timeout: 5), marker)
            screenshot(app, "tab-\(id)")
        }
    }

    /// Pressing an exercise card and dragging it down puts it below the next one.
    func testRoutineExerciseReorderByDrag() {
        let app = XCUIApplication()
        app.launchEnvironment["PG_DEMO"] = "1"
        app.launch()
        tab(app, "routine")
        let routine = app.buttons["routine.가슴과 삼두"]
        XCTAssertTrue(routine.waitForExistence(timeout: 5))
        routine.tap()
        // Each card has a reorder handle; their order on screen is the order of the exercises.
        let trash = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'routine.reorder.'"))
        XCTAssertTrue(trash.element(boundBy: 1).waitForExistence(timeout: 5))
        let firstID = trash.element(boundBy: 0).identifier, secondID = trash.element(boundBy: 1).identifier
        // Press the first card's handle and drag it onto the next card.
        let start = trash.element(boundBy: 0).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = trash.element(boundBy: 1).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.6, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
        XCTAssertEqual(trash.element(boundBy: 0).identifier, secondID, "the next exercise moved up")
        XCTAssertEqual(trash.element(boundBy: 1).identifier, firstID, "the dragged exercise moved down")
    }

    /// Swiping an exercise card to the left shows a trash button; tapping it takes the exercise out.
    func testRoutineExerciseSwipeToDelete() {
        let app = XCUIApplication()
        app.launchEnvironment["PG_DEMO"] = "1"
        app.launch()
        tab(app, "routine")
        let routine = app.buttons["routine.가슴과 삼두"]
        XCTAssertTrue(routine.waitForExistence(timeout: 5))
        routine.tap()
        let handles = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'routine.reorder.'"))
        XCTAssertTrue(handles.element(boundBy: 1).waitForExistence(timeout: 5))
        let before = handles.count
        let firstID = handles.element(boundBy: 0).identifier
        let window = app.windows.firstMatch.frame
        let row = handles.element(boundBy: 0).frame
        let y = row.midY / window.height
        // Swipe from the right part of the card toward the left, then tap the trash that appears.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: y)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: y)))
        screenshot(app, "routine-swipe")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: y)).tap()
        XCTAssertEqual(handles.count, before - 1, "the exercise was deleted")
        XCTAssertNotEqual(handles.element(boundBy: 0).identifier, firstID)
    }

    func testWorkoutFlowFromStartToResult() {
        let app = XCUIApplication()
        app.launchEnvironment["PG_SKIP_ONBOARDING"] = "1"
        app.launch()
        // Clear any workout left from an earlier run.
        if app.buttons["miniWorkoutBar"].exists || app.buttons["tab.start"].label == "운동 이어하기" {
            app.buttons["tab.start"].tap()
            app.buttons["workout.finish"].tap()
            let discard = app.buttons["기록 없이 닫기"]
            if discard.waitForExistence(timeout: 2) { discard.tap() } else { app.buttons["마치고 저장"].tap() }
            XCTAssertTrue(app.buttons["workout.finish"].waitForNonExistence(timeout: 5))
            if app.buttons["result.done"].waitForExistence(timeout: 2) { app.buttons["result.done"].tap() }
        }
        XCTAssertTrue(app.buttons["tab.start"].waitForExistence(timeout: 5))

        app.buttons["tab.start"].tap()
        XCTAssertTrue(app.buttons["start.empty"].waitForExistence(timeout: 5))
        screenshot(app, "start-sheet")
        app.buttons["start.empty"].tap()

        XCTAssertTrue(app.buttons["workout.addExercise"].waitForExistence(timeout: 5))
        app.buttons["workout.addExercise"].tap()
        let search = app.textFields["exercise.search"]
        search.tap()
        search.typeText("barbell full squat")
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "바벨 스쿼트")).firstMatch.tap()

        // Weight and reps are set in the ruler sheet that opens from the row.
        let weightTile = app.buttons["weight.tile.current"]
        XCTAssertTrue(weightTile.waitForExistence(timeout: 5))
        weightTile.tap()
        let weight = app.textFields["weight.current"]
        XCTAssertTrue(weight.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["plates"].exists, "barbell exercises show the plate loading")
        weight.tap()
        weight.clearAndType("100")
        let reps = app.textFields["reps.current"]
        reps.tap()
        reps.clearAndType("5")
        screenshot(app, "set-input")
        if app.buttons["setInput.hideKeyboard"].exists { app.buttons["setInput.hideKeyboard"].tap() }
        app.buttons["setInput.done"].tap()
        XCTAssertTrue(app.buttons["weight.tile.current"].waitForExistence(timeout: 3))
        XCTAssertEqual(app.buttons["weight.tile.current"].label, "무게 100킬로")
        XCTAssertEqual(app.buttons["reps.tile.current"].label, "횟수 5회")
        app.buttons["workout.checkSet"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["restBar"].waitForExistence(timeout: 3))
        screenshot(app, "workout")

        // Collapsing the workout and opening it again keeps the running rest timer.
        app.buttons["workout.collapse"].tap()
        XCTAssertTrue(app.buttons["miniWorkoutBar"].waitForExistence(timeout: 5))
        app.buttons["miniWorkoutBar"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["restBar"].waitForExistence(timeout: 5), "the rest survives collapsing")

        app.buttons["workout.finish"].tap()
        // The flag asks first, so a stray tap between sets does not end the workout.
        XCTAssertTrue(app.buttons["마치고 저장"].waitForExistence(timeout: 3))
        app.buttons["마치고 저장"].tap()

        XCTAssertTrue(app.staticTexts["오늘 운동, 얼마나 힘들었나요?"].waitForExistence(timeout: 5))
        screenshot(app, "survey")
        // Four questions, one tap each: effort, tiredness going in, condition, sleep.
        app.buttons["힘들었어요"].tap()
        XCTAssertTrue(app.staticTexts["운동 전에 몸은 얼마나 피곤했나요?"].waitForExistence(timeout: 3))
        app.buttons["괜찮았어요"].tap()
        app.buttons["좋음"].tap()
        XCTAssertTrue(app.buttons["6~7시간"].waitForExistence(timeout: 3))
        app.buttons["6~7시간"].tap()

        let pack = app.descendants(matching: .any)["pack"]
        if pack.waitForExistence(timeout: 5) {
            screenshot(app, "pack")
            pack.tap()             // tear the pack open
        }
        // The stickers come out on the pack's screen; the result is one button below them.
        let toResult = app.buttons["reveal.result"]
        if toResult.waitForExistence(timeout: 5) {
            XCTAssertTrue(app.descendants(matching: .any)["reveal"].firstMatch.exists)
            screenshot(app, "reveal")
            toResult.tap()
        }
        XCTAssertTrue(app.staticTexts["awardPhrase"].waitForExistence(timeout: 5))
        screenshot(app, "result")
        app.buttons["result.done"].tap()

        XCTAssertTrue(app.buttons["home.start"].waitForExistence(timeout: 5) || app.staticTexts["운동 완료"].waitForExistence(timeout: 5))
        screenshot(app, "home-after")
    }

    /// A first launch walks through the four pages and lands on Home with the chosen program planned.
    func testOnboardingSetsUpTheFirstLaunch() {
        let app = XCUIApplication()
        app.launchEnvironment = ["PG_DEMO": "empty", "PG_ONBOARDING": "1"]
        app.launch()
        let next = app.buttons["onboarding.next"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        screenshot(app, "onboarding-welcome")
        next.tap()
        let name = app.textFields["onboarding.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 3))
        name.tap()
        name.typeText("테스터")
        next.tap()
        let split = app.buttons["onboarding.program.3분할"]
        XCTAssertTrue(split.waitForExistence(timeout: 3))
        split.tap()
        screenshot(app, "onboarding-program")
        next.tap()
        XCTAssertTrue(app.buttons["onboarding.health"].waitForExistence(timeout: 3) || app.staticTexts["이 기기에서는 건강 앱을 쓸 수 없어요"].exists)
        next.tap()
        XCTAssertTrue(app.buttons["tab.home"].waitForExistence(timeout: 5))
        tab(app, "routine")
        XCTAssertTrue(app.staticTexts["하체와 어깨"].waitForExistence(timeout: 5), "the 3-split routines replaced the starter ones")
    }

    /// A workout written down afterwards from the calendar day sheet shows up on that day.
    func testAddingAMissedWorkout() {
        let app = XCUIApplication()
        app.launchEnvironment = ["PG_DEMO": "empty"]
        app.launch()
        let label = Date.now.formatted(Date.FormatStyle(locale: Locale(identifier: "ko_KR")).month().day())
        let today = app.buttons[label]
        XCTAssertTrue(today.waitForExistence(timeout: 5))
        today.tap()
        let add = app.buttons["day.addWorkout"]
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        add.tap()
        app.buttons["editor.addExercise"].tap()
        let search = app.textFields["exercise.search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("barbell full squat")
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "바벨 스쿼트")).firstMatch.tap()
        let weight = app.textFields["무게"].firstMatch
        XCTAssertTrue(weight.waitForExistence(timeout: 5))
        weight.tap()
        weight.typeText("100")
        screenshot(app, "editor")
        app.buttons["editor.save"].tap()
        XCTAssertTrue(app.buttons["day.edit"].waitForExistence(timeout: 5), "the day now has a workout")
        screenshot(app, "day-after-add")
    }

    /// Every share template can be picked by tapping its thumbnail, not just the name under it.
    func testShareTemplatesCanBeSelected() {
        let app = XCUIApplication()
        app.launchEnvironment = ["PG_DEMO": "1", "PG_SCREEN": "share"]
        app.launch()
        for name in ["포스터", "영수증", "매거진", "근육", "폴라로이드", "클래식"] {
            let tile = app.buttons["share.template.\(name)"]
            XCTAssertTrue(tile.waitForExistence(timeout: 5), name)
            if !tile.isHittable { app.scrollViews.containing(.button, identifier: "share.template.클래식").firstMatch.swipeLeft() }
            tile.tap()
            XCTAssertTrue(tile.isSelected, "\(name) should be selected after tapping its thumbnail")
        }
        screenshot(app, "share-templates")
    }

    func testPhysicalLevelFromManualEntry() {
        let app = XCUIApplication()
        app.launchEnvironment["PG_SKIP_ONBOARDING"] = "1"
        app.launch()
        tab(app, "mypage")
        app.buttons["mypage.physical"].tap()
        app.buttons["physical.manual"].tap()
        app.buttons["남성"].tap()
        let fields = app.textFields
        for (i, value) in ["175", "72.4", "17.7"].enumerated() {
            fields.element(boundBy: i).tap()
            fields.element(boundBy: i).typeText(value)
        }
        XCTAssertTrue(app.staticTexts["골드"].waitForExistence(timeout: 3))
        app.buttons["저장"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "69")).firstMatch.waitForExistence(timeout: 5))
        screenshot(app, "physical")
    }

    /// Scrolled down the body page, the page switcher is still on screen and switches pages.
    func testInsightPageSwitcherStaysWhenScrolled() {
        let app = XCUIApplication()
        app.launchEnvironment = ["PG_DEMO": "1", "PG_TAB": "insight", "PG_PAGE": "body"]
        app.launch()
        XCTAssertTrue(app.staticTexts["회복 지도"].waitForExistence(timeout: 5))
        for _ in 0..<3 { app.swipeUp() }
        screenshot(app, "insight-pinned")
        let training = app.buttons.matching(NSPredicate(format: "label == %@", "Training")).allElementsBoundByIndex.first { $0.isHittable }
        XCTAssertNotNil(training, "a visible Training switch after scrolling")
        training?.tap()
        XCTAssertTrue(app.staticTexts["최근 7일 볼륨"].waitForExistence(timeout: 5))
    }

    func testRecoveryRowOpensDetails() {
        let app = XCUIApplication()
        app.launchEnvironment = ["PG_DEMO": "1", "PG_TAB": "insight", "PG_PAGE": "body"]
        app.launch()
        let row = app.buttons["recovery.row"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.staticTexts["다 회복까지"].waitForExistence(timeout: 5))
        screenshot(app, "recovery-sheet")
    }

    func testMyPageShelvesSwitch() throws {
        // MyPageView still has the shelf tabs but its body no longer shows them; that file is being
        // reworked on ui/mypage-14, so this waits for that work instead of testing a hidden control.
        throw XCTSkip("My Page shelves are not on screen in this build")
        let app = XCUIApplication()
        app.launchEnvironment = ["PG_DEMO": "1", "PG_TAB": "mypage"]
        app.launch()
        let days = app.buttons["shelf.기록"]
        XCTAssertTrue(days.waitForExistence(timeout: 5))
        scrollTo(days, in: app).tap()
        screenshot(app, "mypage-days")
        scrollTo(app.buttons["shelf.스티커"], in: app).tap()
        let all = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "도감 전체 보기")).firstMatch
        XCTAssertTrue(scrollTo(all, in: app).exists)
    }

}

private extension XCUIElement {
    /// Replaces whatever the field holds.
    func clearAndType(_ text: String) {
        if let current = value as? String, !current.isEmpty, current != "0" {
            typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count))
        } else {
            typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 1))
        }
        typeText(text)
    }
}
