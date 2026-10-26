import XCTest
@testable import PoketGym

@MainActor
final class NutritionTests: XCTestCase {
    private let profile = NutritionProfile(sex: .male, age: 28, heightCm: 178, weightKg: 78, activity: .moderate, goal: .bulk)
    private var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = .gmt; return c }

    func testTargetsFollowFormulaAndRestDayIsLower() {
        let train = NutritionCalculator.targets(for: profile, trained: true)
        let rest = NutritionCalculator.targets(for: profile, trained: false)
        XCTAssertEqual(NutritionCalculator.bmr(profile), 1757.5, accuracy: 0.01)
        XCTAssertEqual(train.kcal, 2800)
        XCTAssertEqual(rest.kcal, 2600)
        XCTAssertEqual(train.protein, 156)
        XCTAssertEqual(train.fat, 70)
        XCTAssertGreaterThan(train.carbs, rest.carbs)
        XCTAssertEqual(train.creatine, 5)
    }

    func testCarbsNeverFallBelowFloor() {
        var p = profile
        p.goal = .cut; p.weightKg = 120; p.heightCm = 150; p.age = 80; p.sex = .female; p.activity = .light
        XCTAssertGreaterThanOrEqual(NutritionCalculator.targets(for: p, trained: false).carbs, 100)
    }

    func testMealsTotalsAndDayStatus() {
        let store = NutritionStore(directory: nil, calendar: calendar)
        store.profile = profile
        let day = Date(timeIntervalSince1970: 1_800_000_000)
        store.add(Meal(date: day, slot: .lunch, name: "닭가슴살", macros: Macros(kcal: 1500, protein: 100, carbs: 100, fat: 20)))
        store.add(Meal(date: day, slot: .dinner, name: "스테이크", macros: Macros(kcal: 1200, protein: 50, carbs: 20, fat: 40)))
        XCTAssertEqual(store.totals(on: day).kcal, 2700)
        let status = store.status(on: day, trained: true)
        XCTAssertTrue(status.hasMeals)
        XCTAssertTrue(status.proteinHit)   // 150 of 156 is at least 90%
        XCTAssertTrue(status.kcalHit)
        XCTAssertFalse(status.creatine)
        XCTAssertTrue(store.status(on: day.addingTimeInterval(86_400), trained: true).isEmpty)
    }

    func testCreatineStreakAndQuickFoods() {
        let store = NutritionStore(directory: nil, calendar: calendar)
        let today = Date(timeIntervalSince1970: 1_800_000_000)
        for back in 0..<3 { store.setCreatine(true, on: today.addingTimeInterval(Double(-back) * 86_400)) }
        store.setCreatine(true, on: today.addingTimeInterval(-5 * 86_400))
        XCTAssertEqual(store.creatineStreak(now: today), 3)
        store.setCreatine(false, on: today)
        XCTAssertEqual(store.creatineStreak(now: today), 2)   // today still open
        store.add(Meal(date: today, slot: .snack, name: "내 샌드위치", macros: Macros(kcal: 400, protein: 20, carbs: 40, fat: 10)))
        XCTAssertEqual(store.quickFoods.first?.name, "내 샌드위치")
        XCTAssertEqual(store.quickFoods.count, 6)
    }

    func testPersistsToDisk() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("nutrition-test-\(UUID())")
        defer { try? FileManager.default.removeItem(at: dir) }
        let first = NutritionStore(directory: dir, calendar: calendar)
        first.profile = profile
        let meal = Meal(date: .now, slot: .breakfast, name: "오트밀", macros: Macros(kcal: 500, protein: 30, carbs: 60, fat: 10))
        first.add(meal)
        first.setCreatine(true, on: .now)
        let second = NutritionStore(directory: dir, calendar: calendar)
        XCTAssertEqual(second.profile, profile)
        XCTAssertEqual(second.meals(on: .now).first?.name, "오트밀")
        XCTAssertTrue(second.creatineTaken(on: .now))
    }

    func testPhotoIsSavedAndRemovedWithTheMeal() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("nutrition-test-\(UUID())")
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = NutritionStore(directory: dir, calendar: calendar)
        let image = UIGraphicsImageRenderer(size: CGSize(width: 2000, height: 1000)).image { ctx in
            UIColor.red.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 2000, height: 1000))
        }
        let file = try XCTUnwrap(store.savePhoto(image))
        let meal = Meal(date: .now, slot: .lunch, name: "사진만", macros: Macros(), photoFile: file)
        store.add(meal)
        XCTAssertNotNil(store.photo(file))
        XCTAssertEqual(store.lastPhotoMeal(on: .now)?.id, meal.id)
        let path = dir.appendingPathComponent("MealPhotos/\(file)").path
        XCTAssertTrue(FileManager.default.fileExists(atPath: path))
        store.delete(id: meal.id)
        XCTAssertFalse(FileManager.default.fileExists(atPath: path))
    }

    func testProfileFollowsLatestBodyMeasurement() {
        let store = NutritionStore(directory: nil, calendar: calendar)
        store.syncBody(from: BodyComposition(date: .now, sex: .male, heightCm: 180, weightKg: 80, bodyFatPercent: 15, source: .manual))
        XCTAssertNil(store.profile)   // nothing to sync until the goal is set
        store.profile = profile
        store.syncBody(from: BodyComposition(date: .now, sex: .female, heightCm: 165, weightKg: 58.5, bodyFatPercent: 22, source: .health))
        XCTAssertEqual(store.profile?.sex, .female)
        XCTAssertEqual(store.profile?.heightCm, 165)
        XCTAssertEqual(store.profile?.weightKg, 58.5)
        XCTAssertEqual(store.profile?.age, 28)   // age is kept
        XCTAssertEqual(store.profile?.goal, .bulk)
    }

    func testMealSlotFitsTimeOfDay() {
        func at(_ hour: Int) -> Date { calendar.date(bySettingHour: hour, minute: 0, second: 0, of: Date(timeIntervalSince1970: 1_800_000_000))! }
        XCTAssertEqual(MealSlot.current(at: at(8), calendar: calendar), .breakfast)
        XCTAssertEqual(MealSlot.current(at: at(12), calendar: calendar), .lunch)
        XCTAssertEqual(MealSlot.current(at: at(16), calendar: calendar), .snack)
        XCTAssertEqual(MealSlot.current(at: at(19), calendar: calendar), .dinner)
    }
}
