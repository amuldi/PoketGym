import SwiftUI

/// The day's eating in one card under Home's today row: calories, three macro bars, the creatine check
/// and the way to add a meal. Before the goal is set it is one line that opens the setup.
struct NutritionHomeRow: View {
    @Environment(\.theme) private var theme
    @Environment(NutritionStore.self) private var nutrition
    @Environment(AppNavigator.self) private var navigator
    @AppStorage(NutritionSettings.enabledKey) private var enabled = true
    let store: WorkoutStore
    @State private var adding = false
    @State private var settingUp = false

    var body: some View {
        if enabled {
            Group {
                if let targets = nutrition.targets(trained: !store.sessions(on: .now).isEmpty) { card(targets) } else { setupCard }
            }
            .sheet(isPresented: $adding) { MealSheet().environment(\.theme, theme).preferredColorScheme(theme.colorScheme) }
            .sheet(isPresented: $settingUp) {
                NutritionSetupView(store: store, nutrition: nutrition, asSheet: true)
                    .environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
            }
        }
    }

    private func card(_ t: NutritionTargets) -> some View {
        let total = nutrition.totals(on: .now)
        let left = max(t.protein - total.protein, 0)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("식단").font(.pg(size: 12, weight: .bold)).muted()
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(total.kcal.kcalText).font(PGFont.display(26)).monospacedDigit()
                        Text("/ \(t.kcal.kcalText) kcal").font(.pg(size: 12, weight: .bold)).muted()
                    }
                    .lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 8)
                Button { adding = true } label: {
                    Label("기록", systemImage: "plus").font(.pg(size: 14, weight: .black))
                        .padding(.horizontal, 16).frame(height: 40)
                        .foregroundStyle(theme.onActionFill).background(theme.actionFill, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("식사 기록").accessibilityIdentifier("home.addMeal")
            }
            HStack(spacing: 10) {
                bar("단백질", total.protein, t.protein, MacroColor.protein)
                bar("탄수", total.carbs, t.carbs, MacroColor.carbs(theme))
                bar("지방", total.fat, t.fat, MacroColor.fat)
            }
            HStack(spacing: 8) {
                creatineChip(t.creatine)
                Text(left > 0 ? "단백질 \(left)g 남음" : "단백질 목표 달성").font(.pg(size: 12, weight: .bold))
                    .padding(.horizontal, 10).frame(height: 28)
                    .background(.primary.opacity(0.12), in: Capsule())
                Spacer(minLength: 0)
            }
        }
        .pgCard(padding: 16)
        .contentShape(Rectangle())
        .onTapGesture { navigator.showInsight(.nutrition) }
        .accessibilityIdentifier("home.nutrition")
    }

    private func bar(_ title: String, _ value: Int, _ goal: Int, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 3) {
                Text(title).font(.pg(size: 11, weight: .bold)).muted()
                Spacer(minLength: 0)
                Text("\(value)/\(goal)g").font(.pg(size: 11, weight: .bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            }
            PGBlockBar(fraction: goal == 0 ? 0 : Double(value) / Double(goal), color: color)
                .frame(height: 8)
        }
        .frame(maxWidth: .infinity)
    }

    private func creatineChip(_ grams: Int) -> some View {
        let taken = nutrition.creatineTaken(on: .now)
        return Button { nutrition.setCreatine(!taken, on: .now) } label: {
            HStack(spacing: 4) {
                if taken { Image(systemName: "checkmark").font(.pg(size: 11, weight: .black)) }
                Text("크레아틴 \(grams)g").font(.pg(size: 12, weight: .bold))
            }
            .padding(.horizontal, 10).frame(height: 28)
            .foregroundStyle(taken ? Color(hex: 0x10120A) : theme.text)
            .background(taken ? MacroColor.creatine : Color.primary.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(taken ? "크레아틴 먹음" : "크레아틴 아직")
        .accessibilityIdentifier("home.creatine")
    }

    private var setupCard: some View {
        Button { settingUp = true } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("식단").font(.pg(size: 12, weight: .bold)).muted()
                    Text("하루 목표 정하기").font(.pg(size: 18, weight: .bold))
                    Text("칼로리 · 단백질 · 크레아틴을 계산해요").font(.pg(size: 12)).muted()
                }
                Spacer(minLength: 4)
                PGChevron()
            }
            .pgCard(padding: 16)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.nutritionSetup")
    }
}
