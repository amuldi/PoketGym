import SwiftUI

struct ExerciseLibraryView: View {
    let exercises: [Exercise]

    var body: some View {
        List(exercises) { exercise in
            NavigationLink {
                ExerciseDetailView(exercise: exercise)
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(exercise.name).font(.headline)
                    Text(exercise.contributions.map(\.muscle.displayName).joined(separator: " · "))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("운동 라이브러리")
    }
}

struct ExerciseDetailView: View {
    let exercise: Exercise

    var body: some View {
        List {
            Section {
                ForEach(exercise.contributions.sorted { $0.weight > $1.weight }, id: \.muscle) { c in
                    LabeledContent(c.muscle.displayName,
                                   value: c.weight.formatted(.percent.precision(.fractionLength(0))))
                }
            } header: {
                Text("추정 근육 기여도")
            } footer: {
                Text("실제 근활성도 측정값이 아닌 운동별 추정 가중치입니다.")
            }
        }
        .navigationTitle(exercise.name)
    }
}

/// Multi-purpose exercise picker presented as a sheet.
struct ExercisePickerView: View {
    let exercises: [Exercise]
    var excludedIDs: Set<String> = []
    let onPick: (Exercise) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(exercises.filter { !excludedIDs.contains($0.id) }) { exercise in
                Button(exercise.name) {
                    onPick(exercise)
                    dismiss()
                }
            }
            .navigationTitle("운동 선택")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
            }
        }
    }
}
