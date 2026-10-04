import SwiftUI

struct InsightsView: View {
    let sessions: [WorkoutSession]

    private var loads: [(muscle: Muscle, value: Double)] {
        MuscleLoadCalculator().load(for: sessions)
            .map { (muscle: $0.key, value: $0.value) }
            .sorted { $0.value > $1.value }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(loads, id: \.muscle) { item in
                        LabeledContent(item.muscle.displayName,
                                       value: item.value.formatted(.number.precision(.fractionLength(0))))
                    }
                } header: {
                    Text("예상 근육 부하 (Estimated Muscle Load)")
                } footer: {
                    Text("실제 근활성도 측정값이 아닌 볼륨 기반 추정치입니다.")
                }
            }
            .navigationTitle("인사이트")
        }
    }
}
