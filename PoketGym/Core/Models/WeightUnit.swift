import Foundation

/// The unit weights are shown and typed in. Everything is stored in kg; only display and input
/// convert, so switching the unit never changes a saved set.
enum WeightUnit: String, CaseIterable, Sendable {
    case kg, lb

    static let storageKey = "weightUnit"
    static let lbPerKg = 2.2046226218

    /// The user's choice from Settings (kg until changed).
    static var current: WeightUnit {
        WeightUnit(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .kg
    }

    var symbol: String { rawValue }
    var displayName: String { self == .kg ? "킬로그램 (kg)" : "파운드 (lb)" }
    /// How VoiceOver says the unit.
    var spoken: String { self == .kg ? "킬로" : "파운드" }

    /// A kg value in this unit.
    func display(_ kg: Double) -> Double { self == .kg ? kg : kg * Self.lbPerKg }
    /// A value in this unit, back to kg for storage.
    func kg(from value: Double) -> Double { self == .kg ? value : value / Self.lbPerKg }

    /// One notch on the ruler and the ± buttons: the smallest common jump in a gym.
    var step: Double { self == .kg ? 2.5 : 5 }
    /// Ruler labels every this many units.
    var rulerLabelEvery: Double { self == .kg ? 10 : 25 }
    var rulerRange: ClosedRange<Double> { self == .kg ? 0...500 : 0...1_100 }
    /// The empty Olympic bar.
    var barWeight: Double { self == .kg ? 20 : 45 }
    var plates: [Double] { self == .kg ? [25, 20, 15, 10, 5, 2.5, 1.25] : [45, 35, 25, 10, 5, 2.5] }
    var plateCalculator: PlateCalculator { PlateCalculator(barKg: barWeight, platesKg: plates) }

    /// "72.5", "160": whole numbers for big values, one decimal at most for set weights.
    func number(_ kg: Double) -> String {
        // Pounds snap to the nearest half pound, so kg-era records read "66lb", not "66.1lb".
        let value = self == .kg ? kg : (display(kg) * 2).rounded() / 2
        return value.formatted(.number.precision(.fractionLength(abs(value) >= 100 ? 0...0 : 0...1)))
    }

    /// Large totals: tonnes in kg ("156.1", "t"), thousands of pounds in lb ("344.1", "k lb").
    func big(_ kg: Double) -> (value: String, unit: String) {
        let value = display(kg) / 1_000
        return (value.formatted(.number.precision(.fractionLength(1))), self == .kg ? "t" : "k lb")
    }
}

extension Double {
    /// A weight stored in kg, written in the user's unit: "72.5kg", "160lb".
    var kgText: String { WeightUnit.current.number(self) + WeightUnit.current.symbol }

    /// The number alone, in the user's unit (for PGNumber, which draws the unit itself).
    var weightNumber: String { WeightUnit.current.number(self) }
}
