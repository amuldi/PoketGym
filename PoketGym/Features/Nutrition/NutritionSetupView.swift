import SwiftUI

/// Body numbers, training week and goal: enough to work out the day's calories and macros. Opened as a
/// sheet the first time, and from My Page afterwards, where every change is saved as it is made.
struct NutritionSetupView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(NutritionStore.self) private var nutrition
    @AppStorage(NutritionSettings.enabledKey) private var enabled = true
    let store: WorkoutStore
    var asSheet = false
    @State private var p: NutritionProfile

    init(store: WorkoutStore, nutrition: NutritionStore, asSheet: Bool = false) {
        self.store = store
        self.asSheet = asSheet
        var start = nutrition.profile ?? NutritionProfile()
        if nutrition.profile == nil, let body = store.bodyCompositions.first {
            start.sex = body.sex; start.heightCm = body.heightCm.rounded(); start.weightKg = body.weightKg.rounded()
        }
        _p = State(initialValue: start)
    }

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: PGMetric.gap + 4) {
                    Text("식단 목표").font(PGFont.question).padding(.top, 4)
                    Text("몸과 운동 횟수로 하루 칼로리와 영양소를 계산해요. 한 번만 정하면 돼요.").font(.pg(size: 13)).muted().padding(.top, -8)
                    PGSegment(options: [(BiologicalSex.male, "남"), (BiologicalSex.female, "여")], selection: $p.sex)
                    VStack(spacing: 0) {
                        stepRow("나이", "\(p.age)세", Binding(get: { Double(p.age) }, set: { p.age = Int($0) }), 1, 14...90)
                        Divider().overlay(.primary.opacity(0.12))
                        stepRow("키", "\(Int(p.heightCm))cm", $p.heightCm, 1, 120...230)
                        Divider().overlay(.primary.opacity(0.12))
                        stepRow("체중", "\(p.weightKg.formatted(.number.precision(.fractionLength(0...1))))kg", $p.weightKg, 0.5, 30...250)
                    }
                    .padding(.horizontal, 14).pgCard(padding: 0)
                    section("일주일 운동")
                    PGSegment(options: ActivityLevel.allCases.map { ($0, $0.displayName) }, selection: $p.activity)
                    section("목표")
                    PGSegment(options: NutritionGoal.allCases.map { ($0, $0.displayName) }, selection: $p.goal)
                    section("하루 목표")
                    targetsCard
                    if nutrition.profile == nil {
                        Button { nutrition.profile = p; if asSheet { dismiss() } } label: {
                            Text("목표 저장").font(.pg(size: 16, weight: .black)).frame(maxWidth: .infinity, minHeight: 52)
                                .foregroundStyle(theme.onActionFill).background(theme.actionFill, in: Capsule())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("nutrition.save")
                    } else {
                        Toggle(isOn: $enabled) { Text("식단 기능 사용").font(.pg(size: 14)) }
                            .frame(minHeight: 44).pgCard(padding: 12)
                            .accessibilityIdentifier("nutrition.enabled")
                    }
                    Text("목표는 일반적인 공식(Mifflin-St Jeor)으로 계산한 추정치이며 의학적 조언이 아닙니다. 신장 질환이 있다면 크레아틴 복용 전에 전문가와 상담하세요.")
                        .font(.pg(size: 11)).muted()
                }
                .padding(PGMetric.screenPadding)
                .foregroundStyle(theme.text)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
        .onChange(of: p) { _, new in if nutrition.profile != nil { nutrition.profile = new } }
        .presentationDragIndicator(.visible)
    }

    private func section(_ title: String) -> some View { Text(title).font(PGFont.section).muted().padding(.top, 4) }

    private func stepRow(_ title: String, _ shown: String, _ value: Binding<Double>, _ step: Double, _ range: ClosedRange<Double>) -> some View {
        Stepper(value: value, in: range, step: step) {
            HStack {
                Text(title).font(.pg(size: 14))
                Spacer()
                Text(shown).font(PGFont.display(18)).monospacedDigit()
            }
        }
        .frame(minHeight: 48)
    }

    /// Training day and rest day side by side.
    private var targetsCard: some View {
        let train = NutritionCalculator.targets(for: p, trained: true)
        let rest = NutritionCalculator.targets(for: p, trained: false)
        return HStack(alignment: .top, spacing: 12) {
            column("운동한 날", train)
            Divider().overlay(.primary.opacity(0.12))
            column("쉬는 날", rest)
        }
        .pgCard()
        .accessibilityElement(children: .combine)
    }

    private func column(_ title: String, _ t: NutritionTargets) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.pg(size: 11, weight: .bold)).muted()
            PGNumber(value: t.kcal.kcalText, unit: "kcal", size: 26)
            Text("단백질 \(t.protein)g").font(.pg(size: 12, weight: .bold))
            Text("탄수 \(t.carbs)g · 지방 \(t.fat)g").font(.pg(size: 12)).muted()
            Text("크레아틴 \(t.creatine)g").font(.pg(size: 12)).muted()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
