import SwiftUI

/// Analysis page for eating: one line on what is left today, the four bars, the week against the goal,
/// protein days and creatine streak, and a tip or two worked out from today's training.
struct NutritionPage: View {
    @Environment(\.theme) private var theme
    @Environment(NutritionStore.self) private var nutrition
    @AppStorage(NutritionSettings.enabledKey) private var enabled = true
    let store: WorkoutStore
    @State private var adding = false
    @State private var settingUp = false

    private var calendar: Calendar { .current }

    var body: some View {
        Group {
            if !enabled {
                PGEmptyCard(message: "식단 기능이 꺼져 있어요", action: ("켜기", { enabled = true })) {
                    Image(systemName: "fork.knife").font(.pg(size: 30)).muted()
                }
            } else if nutrition.profile == nil {
                PGEmptyCard(message: "몸과 운동 횟수로 하루 칼로리,\n단백질, 크레아틴을 계산해 드려요", action: ("목표 정하기", { settingUp = true })) {
                    Image(systemName: "fork.knife").font(.pg(size: 30)).muted()
                }
                .accessibilityIdentifier("nutrition.setup")
            } else {
                content
            }
        }
        .sheet(isPresented: $adding) { MealSheet().environment(\.theme, theme).preferredColorScheme(theme.colorScheme) }
        .sheet(isPresented: $settingUp) {
            NutritionSetupView(store: store, nutrition: nutrition, asSheet: true)
                .environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
    }

    @ViewBuilder
    private var content: some View {
        let trained = !store.sessions(on: .now).isEmpty
        if let t = nutrition.targets(trained: trained) {
            let total = nutrition.totals(on: .now)
            todayCard(t, total, trained: trained)
            weekCard
            statTiles
            tips(t, total, trained: trained)
        }
    }

    // MARK: Today

    private func headline(_ t: NutritionTargets, _ total: Macros) -> String {
        if nutrition.meals(on: .now).isEmpty { return "오늘 첫 끼를 기록해 보세요" }
        let left = t.protein - total.protein
        return left > 0 ? "단백질이 \(left)g 남았어요" : "단백질 목표를 채웠어요"
    }

    private func todayCard(_ t: NutritionTargets, _ total: Macros, trained: Bool) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("오늘의 섭취").font(.pg(size: 12, weight: .bold)).muted()
                Text(headline(t, total)).font(.pg(size: 22, weight: .black))
                Text("\(trained ? "운동한 날" : "쉬는 날") 목표 \(t.kcal.kcalText)kcal · 남은 \(max(t.kcal - total.kcal, 0).kcalText)")
                    .font(.pg(size: 13)).muted()
            }
            meter("칼로리", "\(total.kcal.kcalText) / \(t.kcal.kcalText)", total.kcal, t.kcal, theme.cardBar)
            meter("단백질", "\(total.protein) / \(t.protein)g", total.protein, t.protein, MacroColor.protein)
            meter("탄수화물", "\(total.carbs) / \(t.carbs)g", total.carbs, t.carbs, MacroColor.carbs(theme))
            meter("지방", "\(total.fat) / \(t.fat)g", total.fat, t.fat, MacroColor.fat)
            Button { adding = true } label: {
                Label("식사 기록", systemImage: "plus").font(.pg(size: 14, weight: .black))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .foregroundStyle(theme.onActionFill).background(theme.actionFill, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .pgCard()
        .accessibilityIdentifier("nutrition.today")
    }

    private func meter(_ title: String, _ value: String, _ amount: Int, _ goal: Int, _ color: Color) -> some View {
        VStack(spacing: 6) {
            HStack {
                Text(title).font(.pg(size: 13, weight: .bold))
                Spacer()
                Text(value).font(.pg(size: 13, weight: .bold)).monospacedDigit().muted()
            }
            PGBlockBar(fraction: goal == 0 ? 0 : Double(amount) / Double(goal), color: color).frame(height: 8)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Week

    private struct DayBar: Identifiable {
        let date: Date
        let kcal: Int
        let hit: Bool
        var id: Date { date }
    }

    private var weekDays: [DayBar] {
        let today = calendar.startOfDay(for: .now)
        return (0..<7).reversed().compactMap { back in
            guard let day = calendar.date(byAdding: .day, value: -back, to: today) else { return nil }
            let trained = !store.sessions(on: day).isEmpty
            let status = nutrition.status(on: day, trained: trained)
            return DayBar(date: day, kcal: nutrition.totals(on: day).kcal, hit: status.kcalHit)
        }
    }

    private var weekCard: some View {
        let days = weekDays
        let goal = nutrition.targets(trained: true)?.kcal ?? 2500
        let top = Double(max(days.map(\.kcal).max() ?? 0, goal)) * 1.08
        let height: CGFloat = 96
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("이번 주 칼로리").font(PGFont.section)
                Spacer()
                Text("목표 \(goal.kcalText)").font(.pg(size: 12, weight: .bold)).monospacedDigit().muted()
            }
            HStack(alignment: .bottom, spacing: 7) {
                ForEach(days) { day in
                    let isToday = calendar.isDateInToday(day.date)
                    VStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(isToday ? MacroColor.protein : (day.hit ? theme.cardBar : Color.primary.opacity(0.22)))
                            .frame(height: max(CGFloat(Double(day.kcal) / top) * height, 6))
                        Text(day.date.formatted(.ko.weekday(.narrow))).font(.pg(size: 11, weight: .bold)).muted()
                    }
                    .frame(maxWidth: .infinity, alignment: .bottom)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(day.date.formatted(.ko.weekday(.wide))) \(day.kcal)킬로칼로리")
                }
            }
            .frame(height: height + 22, alignment: .bottom)
            .overlay(alignment: .bottom) {
                Rectangle().fill(.primary.opacity(0.35)).frame(height: 1)
                    .offset(y: -(22 + CGFloat(Double(goal) / top) * height))
            }
        }
        .pgCard()
        .accessibilityIdentifier("nutrition.week")
    }

    // MARK: Stats

    private var statTiles: some View {
        let proteinDays = weekDays.filter { nutrition.status(on: $0.date, trained: !store.sessions(on: $0.date).isEmpty).proteinHit }.count
        return HStack(spacing: 12) {
            tile("단백질 달성", "\(proteinDays)", "/ 7일")
            tile("크레아틴", "\(nutrition.creatineStreak())", "일 연속")
        }
    }

    private func tile(_ title: String, _ value: String, _ unit: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.pg(size: 12, weight: .bold)).muted()
            PGNumber(value: value, unit: unit, size: 30)
        }
        .frame(maxWidth: .infinity, alignment: .leading).pgCard(padding: 14)
        .accessibilityElement(children: .combine)
    }

    // MARK: Tips

    private func tips(_ t: NutritionTargets, _ total: Macros, trained: Bool) -> some View {
        var items: [(String, String, Color)] = []
        if trained, let rest = nutrition.targets(trained: false), t.carbs > rest.carbs {
            let volume = store.sessions(on: .now).reduce(0) { $0 + $1.volume }
            items.append(("오늘 운동 → 탄수 +\(t.carbs - rest.carbs)g",
                          "\(volume.weightNumber)\(WeightUnit.current.symbol)을 들었어요. 쉬는 날보다 탄수화물 목표를 올렸어요.", MacroColor.protein))
        }
        let left = t.protein - total.protein
        if left > 0, !nutrition.meals(on: .now).isEmpty {
            let grams = Int((Double(left) / 0.23 / 10).rounded(.up)) * 10
            items.append(("닭가슴살 약 \(grams)g이면 채워요", "단백질 \(left)g가 남았어요. 닭가슴살 100g에 단백질이 약 23g 들어 있어요.", MacroColor.fat))
        }
        if !nutrition.creatineTaken(on: .now) {
            items.append(("오늘 크레아틴 \(t.creatine)g 아직이에요", "하루 3~5g을 꾸준히 먹는 게 중요해요. 시간은 상관없어요.", MacroColor.creatine))
        }
        return VStack(spacing: 10) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .top, spacing: 10) {
                    Circle().fill(item.2).frame(width: 9, height: 9).padding(.top, 6)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.0).font(.pg(size: 14, weight: .bold))
                        Text(item.1).font(.pg(size: 12)).muted()
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading).pgCard(padding: 14)
                .accessibilityElement(children: .combine)
            }
        }
    }
}
