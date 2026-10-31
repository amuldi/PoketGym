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

    private func openRoutineDetail(_ app: XCUIApplication) -> XCUIElementQuery {
        app.launchEnvironment["PG_DEMO"] = "1"
        app.launch()
        tab(app, "routine")
        let routine = app.buttons["routine.가슴과 삼두"]
        XCTAssertTrue(routine.waitForExistence(timeout: 5))
        routine.tap()
        let cards = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'routine.item.'"))
        XCTAssertTrue(cards.element(boundBy: 1).waitForExistence(timeout: 5))
        return cards
    }

    /// Ids of the exercise cards from top to bottom.
    private func order(_ cards: XCUIElementQuery) -> [String] {
        cards.allElementsBoundByIndex.sorted { $0.frame.minY < $1.frame.minY }.map(\.identifier)
    }

    /// Pressing and holding an exercise card, then dragging it down, puts it below the next one.
    func testRoutineExerciseReorderByLongPress() {
        let app = XCUIApplication()
        let cards = openRoutineDetail(app)
        let before = order(cards)
        let first = app.buttons[before[0]], second = app.buttons[before[1]]
        first.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.8, thenDragTo: second.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)),
                   withVelocity: .slow, thenHoldForDuration: 0.5)
        sleep(1)
        screenshot(app, "routine-reordered")
        let after = order(cards)
        XCTAssertEqual(Array(after.prefix(2)), [before[1], before[0]], "the held card moved below the next one")
        XCTAssertEqual(Set(after), Set(before), "nothing was lost")
    }

    /// Swiping a card left takes the exercise out; the toast brings it back; the last one stays.
    func testRoutineExerciseSwipeToDeleteAndUndo() {
        let app = XCUIApplication()
        let cards = openRoutineDetail(app)
        let before = order(cards)
        app.buttons[before[0]].swipeLeft()
        // The swipe button reads "빼기"; depending on the system it is found by its label or its symbol name.
        let remove = app.buttons.matching(NSPredicate(format: "label == '빼기' OR identifier == 'trash'")).firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 3))
        remove.tap()
        XCTAssertTrue(app.buttons[before[0]].waitForNonExistence(timeout: 3), "the exercise was taken out")
        XCTAssertEqual(order(cards), Array(before.dropFirst()))
        let undo = app.buttons["toast.undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 3))
        undo.tap()
        XCTAssertTrue(app.buttons[before[0]].waitForExistence(timeout: 3), "undo put it back")
        XCTAssertEqual(order(cards), before, "in its old place")
        // Down to one exercise: the last one is not removed.
        for id in before.dropLast() {
            app.buttons[id].swipeLeft()
            XCTAssertTrue(remove.waitForExistence(timeout: 3)); remove.tap()
            XCTAssertTrue(app.buttons[id].waitForNonExistence(timeout: 3))
        }
        app.buttons[before.last!].swipeLeft()
        XCTAssertTrue(remove.waitForExistence(timeout: 3)); remove.tap()
        XCTAssertTrue(app.staticTexts["종목이 하나는 있어야 해요. 루틴을 지우려면 오른쪽 위 휴지통을 눌러요"].waitForExistence(timeout: 3))
        XCTAssertEqual(cards.count, 1, "the last exercise stays")
        screenshot(app, "routine-last-exercise")
    }

    /// Tapping a card opens the wheels; the new sets and reps show on the card.
    func testRoutineCardEditsSetsAndReps() {
        let app = XCUIApplication()
        let cards = openRoutineDetail(app)
        let id = order(cards)[0]
        app.buttons[id].tap()
        let wheels = app.pickerWheels
        XCTAssertTrue(wheels.element(boundBy: 1).waitForExistence(timeout: 3))
        wheels.element(boundBy: 0).adjust(toPickerWheelValue: "5 세트")
        wheels.element(boundBy: 1).adjust(toPickerWheelValue: "12 회")
        screenshot(app, "routine-sets-reps")
        app.buttons["setsReps.done"].tap()
        XCTAssertTrue(app.buttons[id].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons[id].label.contains("5세트 12회"), app.buttons[id].label)
    }

    /// The name changes in place; the red trash deletes at once and the list offers an undo.
    func testRoutineRenameInPlaceAndDeleteWithUndo() {
        let app = XCUIApplication()
        _ = openRoutineDetail(app)
        app.buttons["routine.rename"].tap()
        let field = app.textFields["routine.nameField"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 12) + "밀기 A\n")
        XCTAssertTrue(app.buttons["routine.rename"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["routine.rename"].label.contains("밀기 A"))
        app.buttons["routine.delete"].tap()
        XCTAssertTrue(app.buttons["routine.밀기 A"].waitForNonExistence(timeout: 5), "deleted at once")
        let undo = app.buttons["toast.undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 3))
        screenshot(app, "routine-deleted-toast")
        undo.tap()
        XCTAssertTrue(app.buttons["routine.밀기 A"].waitForExistence(timeout: 3), "undo brought it back")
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

    /// A first launch walks through the intro and the setup and lands on Home with the recommended program planned.
    func testOnboardingSetsUpTheFirstLaunch() {
        let app = XCUIApplication()
        app.launchEnvironment = ["PG_DEMO": "empty", "PG_ONBOARDING": "1"]
        app.launch()
        let next = app.buttons["onboarding.next"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        screenshot(app, "onboarding-stickers")
        next.tap()
        next.tap()
        XCTAssertTrue(app.buttons["onboarding.restore"].waitForExistence(timeout: 3))
        screenshot(app, "onboarding-features")
        next.tap()
        app.buttons["onboarding.goal.muscle"].tap()
        next.tap()
        app.buttons["onboarding.exp.1"].tap()
        next.tap()
        XCTAssertFalse(next.isEnabled, "the body page needs height, weight and age")
        for (field, value) in [("height", "175"), ("weight", "70"), ("age", "30")] {
            let input = app.textFields["onboarding.field.\(field)"]
            input.tap()
            input.typeText(value)
        }
        app.buttons["남자"].tap()
        screenshot(app, "onboarding-body")
        XCTAssertTrue(next.isEnabled)
        next.tap()
        XCTAssertTrue(app.buttons["onboarding.day.4"].waitForExistence(timeout: 3))
        next.tap()
        let bench = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "바벨 벤치 프레스")).firstMatch
        XCTAssertTrue(bench.waitForExistence(timeout: 3), "the push day of a 3-day plan is shown first")
        screenshot(app, "onboarding-result")
        next.tap()
        XCTAssertTrue(app.buttons["onboarding.health"].waitForExistence(timeout: 3) || app.staticTexts["이 기기에서는 건강 앱을 쓸 수 없어요"].exists)
        next.tap()
        XCTAssertTrue(app.buttons["tab.home"].waitForExistence(timeout: 5))
        tab(app, "routine")
        XCTAssertTrue(app.staticTexts["당기기"].waitForExistence(timeout: 5), "the recommended routines replaced the starter ones")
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

    /// The routine tab's program finder lists programs by group, searches, and starts one.
    func testProgramPickerLists5x5() {
        let app = XCUIApplication()
        app.launchEnvironment = ["PG_DEMO": "1", "PG_TAB": "routine"]
        app.launch()
        let programs = app.buttons["routine.programs"]
        XCTAssertTrue(programs.waitForExistence(timeout: 5))
        programs.tap()
        XCTAssertTrue(app.buttons["program.5×5 스트렝스"].waitForExistence(timeout: 5))
        screenshot(app, "programs")
        let search = app.textFields["program.search"]
        search.tap()
        search.typeText("덤벨")
        XCTAssertTrue(app.buttons["program.덤벨 전신 3일"].waitForExistence(timeout: 3))
        screenshot(app, "programs-search")
        app.buttons["검색어 지우기"].tap()
        app.buttons["program.5×5 스트렝스"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["5×5 A"].waitForExistence(timeout: 3))
        screenshot(app, "program-detail")
        app.buttons["program.start"].tap()
        XCTAssertTrue(app.buttons["바꾸기"].waitForExistence(timeout: 3))
        app.buttons["바꾸기"].tap()
        XCTAssertTrue(app.staticTexts["5×5 A"].waitForExistence(timeout: 5))
        screenshot(app, "programs-applied")
    }

    /// An exercise's page from the library shows how it has gone.
    func testExerciseTrendFromLibrary() {
        let app = XCUIApplication()
        app.launchEnvironment = ["PG_DEMO": "1", "PG_TAB": "routine"]
        app.launch()
        let library = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "운동 라이브러리")).firstMatch
        XCTAssertTrue(library.waitForExistence(timeout: 5))
        library.tap()
        let search = app.textFields["exercise.search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.typeText("barbell bench press")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "바벨 벤치 프레스")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts["기록 추이"].waitForExistence(timeout: 5))
        screenshot(app, "exercise-trend")
    }

    /// Cardio logs minutes and km; a set number cycles 1 -> W -> D; two exercises pair as a superset.
    func testCardioDropSetAndSuperset() {
        let app = XCUIApplication()
        app.launchEnvironment = ["PG_DEMO": "1", "PG_SCREEN": "workout"]
        app.launch()
        let kind = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "workout.setKind.")).firstMatch
        XCTAssertTrue(kind.waitForExistence(timeout: 8))
        kind.tap()   // W
        kind.tap()   // D
        XCTAssertTrue(app.buttons["드롭 세트"].waitForExistence(timeout: 3))
        app.buttons["workout.exerciseMenu"].firstMatch.tap()
        let superset = app.buttons["workout.superset"]
        XCTAssertTrue(superset.waitForExistence(timeout: 3))
        superset.tap()
        // The submenu lists the other exercises by name; the demo routine's second one is the leg press.
        let partner = app.buttons["45도 레그프레스"]
        XCTAssertTrue(partner.waitForExistence(timeout: 3))
        partner.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "슈퍼세트")).firstMatch.waitForExistence(timeout: 3))
        screenshot(app, "drop-superset")

        app.buttons["workout.addExercise"].firstMatch.tap()
        let search = app.textFields["exercise.search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("run")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "런")).firstMatch.tap()
        XCTAssertTrue(app.buttons["cardio.시간.0"].waitForExistence(timeout: 5))
        app.buttons["cardio.시간.0"].tap()
        XCTAssertTrue(app.textFields["cardio.km"].waitForExistence(timeout: 5))
        app.textFields["cardio.km"].tap()
        app.textFields["cardio.km"].typeText("5")
        screenshot(app, "cardio-input")
        app.buttons["cardio.done"].tap()
        screenshot(app, "cardio-row")
    }

    /// Every share template can be picked by tapping its thumbnail, not just the name under it.
    func testShareTemplatesCanBeSelected() {
        let app = XCUIApplication()
        app.launchEnvironment = ["PG_DEMO": "1", "PG_SCREEN": "share"]
        app.launch()
        for name in ["코끼리", "사인", "영수증", "폴라로이드", "기록"] {
            let tile = app.buttons["share.template.\(name)"]
            XCTAssertTrue(tile.waitForExistence(timeout: 5), name)
            if !tile.isHittable { app.scrollViews.containing(.button, identifier: "share.template.코끼리").firstMatch.swipeLeft() }
            tile.tap()
            XCTAssertTrue(tile.isSelected, "\(name) should be selected after tapping its thumbnail")
        }
        screenshot(app, "share-templates")
    }

    /// Tapping an element on the card opens its edit bar with the centering and leveling helpers.
    func testShareElementCanBeCenteredAndLeveled() {
        let app = XCUIApplication()
        app.launchEnvironment = ["PG_DEMO": "1", "PG_SCREEN": "share", "PG_TEMPLATE": "폴라로이드"]
        app.launch()
        XCTAssertTrue(app.buttons["share.template.폴라로이드"].waitForExistence(timeout: 5))
        // The polaroid fills the upper middle of the card.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.3)).tap()
        let level = app.buttons["share.level"]
        XCTAssertTrue(level.waitForExistence(timeout: 3), "edit bar should open on the tapped element")
        level.tap()
        app.buttons["share.center"].tap()
        screenshot(app, "share-edit")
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
