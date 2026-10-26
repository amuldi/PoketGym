import Foundation

enum ActivityLevel: String, Codable, CaseIterable, Sendable {
    case light, moderate, high

    /// Multiplier on the basal metabolic rate for a typical training week.
    var factor: Double {
        switch self {
        case .light: 1.35
        case .moderate: 1.45
        case .high: 1.6
        }
    }

    var displayName: String {
        switch self {
        case .light: "주 1~2회"
        case .moderate: "주 3~4회"
        case .high: "주 5회 이상"
        }
    }
}

enum NutritionGoal: String, Codable, CaseIterable, Sendable {
    case cut, maintain, bulk

    /// Calories added to (or taken from) maintenance on a training day.
    var kcalAdjust: Double {
        switch self {
        case .cut: -450
        case .maintain: 0
        case .bulk: 250
        }
    }

    /// Protein per kg of body weight.
    var proteinPerKg: Double {
        switch self {
        case .cut: 2.2
        case .maintain: 1.8
        case .bulk: 2.0
        }
    }

    var displayName: String {
        switch self {
        case .cut: "감량"
        case .maintain: "유지"
        case .bulk: "벌크"
        }
    }
}

struct NutritionProfile: Codable, Equatable, Sendable {
    var sex: BiologicalSex = .male
    var age = 28
    var heightCm = 175.0
    var weightKg = 72.0
    var activity: ActivityLevel = .moderate
    var goal: NutritionGoal = .maintain
}

/// A day's goals. Grams, except `kcal`.
struct NutritionTargets: Equatable, Sendable {
    let kcal: Int
    let protein: Int
    let carbs: Int
    let fat: Int
    let creatine: Int
}

/// Mifflin-St Jeor basal rate, an activity factor and the goal's adjustment. Protein per kg of body
/// weight, fat 0.9 g per kg, carbohydrates fill the rest. Rest days sit 200 kcal below training days.
enum NutritionCalculator {
    static let restDayKcal = 200.0
    static let fatPerKg = 0.9
    static let minCarbs = 100.0

    static func bmr(_ p: NutritionProfile) -> Double {
        10 * p.weightKg + 6.25 * p.heightCm - 5 * Double(p.age) + (p.sex == .male ? 5 : -161)
    }

    static func targets(for p: NutritionProfile, trained: Bool) -> NutritionTargets {
        let training = bmr(p) * p.activity.factor + p.goal.kcalAdjust
        let kcal = max((trained ? training : training - restDayKcal) / 10, 100).rounded() * 10
        let protein = (p.weightKg * p.goal.proteinPerKg).rounded()
        let fat = (p.weightKg * fatPerKg).rounded()
        let carbs = max(((kcal - protein * 4 - fat * 9) / 4).rounded(), minCarbs)
        return NutritionTargets(kcal: Int(kcal), protein: Int(protein), carbs: Int(carbs), fat: Int(fat), creatine: 5)
    }
}

enum MealSlot: String, Codable, CaseIterable, Sendable {
    case breakfast, lunch, snack, dinner

    var displayName: String {
        switch self {
        case .breakfast: "아침"
        case .lunch: "점심"
        case .snack: "간식"
        case .dinner: "저녁"
        }
    }

    /// The slot that fits the time of day.
    static func current(at date: Date = .now, calendar: Calendar = .current) -> MealSlot {
        switch calendar.component(.hour, from: date) {
        case 4..<10: .breakfast
        case 10..<15: .lunch
        case 15..<17: .snack
        case 17..<23: .dinner
        default: .snack
        }
    }
}

struct Macros: Codable, Equatable, Hashable, Sendable {
    var kcal = 0
    var protein = 0
    var carbs = 0
    var fat = 0

    static func + (a: Macros, b: Macros) -> Macros {
        Macros(kcal: a.kcal + b.kcal, protein: a.protein + b.protein, carbs: a.carbs + b.carbs, fat: a.fat + b.fat)
    }

    var isEmpty: Bool { kcal == 0 && protein == 0 && carbs == 0 && fat == 0 }
}

/// One meal entry. The photo, when there is one, lives in a file named `photoFile`.
struct Meal: Identifiable, Codable, Equatable, Sendable {
    var id = UUID()
    var date: Date
    var slot: MealSlot
    var name: String
    var macros: Macros
    var photoFile: String?
}

/// A food the user can add with one tap.
struct FoodPreset: Codable, Identifiable, Hashable, Sendable {
    var name: String
    var macros: Macros
    var id: String { name }

    static let defaults: [FoodPreset] = [
        FoodPreset(name: "닭가슴살 200g", macros: Macros(kcal: 220, protein: 46, carbs: 0, fat: 3)),
        FoodPreset(name: "현미밥 1공기", macros: Macros(kcal: 310, protein: 6, carbs: 68, fat: 2)),
        FoodPreset(name: "프로틴 쉐이크", macros: Macros(kcal: 130, protein: 25, carbs: 4, fat: 2)),
        FoodPreset(name: "계란 2개", macros: Macros(kcal: 140, protein: 12, carbs: 1, fat: 10)),
        FoodPreset(name: "고구마 1개", macros: Macros(kcal: 130, protein: 2, carbs: 30, fat: 0)),
        FoodPreset(name: "바나나 1개", macros: Macros(kcal: 100, protein: 1, carbs: 26, fat: 0)),
    ]
}

/// What a calendar cell shows about a day's eating.
struct NutritionDayStatus: Equatable, Sendable {
    var hasMeals = false
    var proteinHit = false
    var kcalHit = false
    var creatine = false

    var isEmpty: Bool { !hasMeals && !creatine }
}
