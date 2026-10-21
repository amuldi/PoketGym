import Foundation

/// Plates to load on each side of a barbell for a target weight, heaviest first.
struct PlateCalculator: Sendable {
    /// Standard 20 kg Olympic bar.
    var barKg: Double = 20
    /// Competition plate sizes available in most gyms.
    var platesKg: [Double] = [25, 20, 15, 10, 5, 2.5, 1.25]

    struct Loading: Equatable, Sendable {
        /// One side of the bar, heaviest plate first.
        let perSide: [Double]
        /// What the bar actually weighs with these plates.
        let totalKg: Double
        /// Target minus what could be loaded (0 when exact).
        let shortKg: Double

        var isExact: Bool { shortKg < 0.001 }
    }

    /// Nil when the target is lighter than the empty bar.
    func loading(for targetKg: Double) -> Loading? {
        guard targetKg >= barKg else { return nil }
        var remaining = (targetKg - barKg) / 2
        var side: [Double] = []
        for plate in platesKg {
            while remaining + 0.0001 >= plate {
                side.append(plate)
                remaining -= plate
            }
        }
        let total = barKg + side.reduce(0, +) * 2
        return Loading(perSide: side, totalKg: total, shortKg: max(targetKg - total, 0))
    }
}
