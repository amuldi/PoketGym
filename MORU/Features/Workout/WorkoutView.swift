import SwiftUI

struct WorkoutView: View {
    let sessions: [WorkoutSession]
    private let exercises = MockExercises.all

    var body: some View {
        NavigationStack {
            List(exercises) { exercise in
                VStack(alignment: .leading, spacing: 4) {
                    Text(exercise.name).font(.headline)
                    Text(exercise.contributions
                        .map { "\($0.muscle.displayName) \($0.weight.formatted(.number.precision(.fractionLength(1))))" }
                        .joined(separator: " · "))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("운동")
        }
    }
}
