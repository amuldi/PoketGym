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
        app.launch()
        for (id, marker) in [("home", "HOME"), ("routine", "ROUTINE"), ("insight", "INSIGHT"), ("mypage", "MY PAGE")] {
            tab(app, id)
            XCTAssertTrue(app.staticTexts[marker].waitForExistence(timeout: 5), marker)
            screenshot(app, "tab-\(id)")
        }
    }

    func testWorkoutFlowFromStartToResult() {
        let app = XCUIApplication()
        app.launch()
        // Clear any workout left from an earlier run.
        if app.buttons["miniWorkoutBar"].exists || app.buttons["tab.start"].label == "운동 이어하기" {
            app.buttons["tab.start"].tap()
            app.buttons["workout.finish"].tap()
            let discard = app.buttons["기록 버리기"]
            if discard.waitForExistence(timeout: 2) { discard.tap() }   // a workout without sets closes without asking
            XCTAssertTrue(app.buttons["workout.finish"].waitForNonExistence(timeout: 5))
        }
        XCTAssertTrue(app.buttons["tab.start"].waitForExistence(timeout: 5))

        app.buttons["tab.start"].tap()
        XCTAssertTrue(app.buttons["start.empty"].waitForExistence(timeout: 5))
        screenshot(app, "start-sheet")
        app.buttons["start.empty"].tap()

        XCTAssertTrue(app.buttons["workout.addExercise"].waitForExistence(timeout: 5))
        app.buttons["workout.addExercise"].tap()
        app.searchFields.firstMatch.tap()
        app.searchFields.firstMatch.typeText("barbell full squat")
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

        app.buttons["workout.finish"].tap()

        XCTAssertTrue(app.staticTexts["오늘 운동, 얼마나 힘들었나요?"].waitForExistence(timeout: 5))
        screenshot(app, "survey")
        app.buttons["힘들었어요"].tap()
        app.buttons["좋음"].tap()
        // Sleep is asked only when the Health app has no record of last night.
        if app.buttons["6~7시간"].waitForExistence(timeout: 2) { app.buttons["6~7시간"].tap() }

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

    func testThemeCanBeChanged() {
        let app = XCUIApplication()
        app.launch()
        tab(app, "mypage")
        app.buttons["mypage.settings"].tap()
        app.staticTexts["테마"].firstMatch.tap()
        let chip = app.buttons["theme.COBALT"]
        XCTAssertTrue(chip.waitForExistence(timeout: 5))
        chip.tap()
        XCTAssertTrue(chip.isSelected)
        app.buttons["theme.MONO"].tap()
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
