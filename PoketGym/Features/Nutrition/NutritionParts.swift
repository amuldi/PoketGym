import SwiftUI
import UIKit

/// Colors that name the macros everywhere: protein blue, carbohydrate cream, fat the app's heat red.
enum MacroColor {
    static let protein = Color(hex: 0x6B86B8)
    static let fat = Color(hex: 0xE8452C)
    static let creatine = Color(hex: 0xC9D86A)

    static func carbs(_ theme: Theme) -> Color { theme.cardBar }
}

/// Switch for the whole nutrition feature; off hides the home row, the analysis page and the calendar mode.
enum NutritionSettings {
    static let enabledKey = "nutritionEnabled"
    static let proteinAlertKey = "nutritionProteinAlert"
    static let proteinMinutesKey = "nutritionProteinMinutes"
    static let creatineAlertKey = "nutritionCreatineAlert"
    static let creatineMinutesKey = "nutritionCreatineMinutes"
}

extension Int {
    var kcalText: String { formatted() }
}

/// Meal photo, or a plate glyph when there is none.
struct MealThumb: View {
    @Environment(NutritionStore.self) private var nutrition
    let meal: Meal
    var side: CGFloat = 58

    var body: some View {
        Group {
            if let file = meal.photoFile, let image = nutrition.photo(file) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: "fork.knife").font(.pg(size: side * 0.34, weight: .bold)).muted()
                    .frame(maxWidth: .infinity, maxHeight: .infinity).background(.primary.opacity(0.08))
            }
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: side * 0.2, style: .continuous))
    }
}

/// Four numbers: calories, protein, carbohydrates, fat.
struct MacroSummary: View {
    let macros: Macros

    var body: some View {
        HStack(spacing: 6) {
            cell("\(macros.kcal.kcalText)", "kcal")
            cell("\(macros.protein)g", "단백질")
            cell("\(macros.carbs)g", "탄수")
            cell("\(macros.fat)g", "지방")
        }
    }

    private func cell(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(PGFont.display(15)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.pg(size: 11, weight: .bold)).muted()
        }
        .frame(maxWidth: .infinity).padding(.vertical, 9)
        .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
