import SwiftUI

/// Logging screen for the store's active workout.
struct ActiveWorkoutView: View {
    let store: WorkoutStore
    @Environment(\.dismiss) private var dismiss
    @State private var showingPicker = false
    @State private var addSetTarget: AddSetTarget?

    private struct AddSetTarget: Identifiable {
        let exerciseID: String
        var id: String { exerciseID }
    }

    var body: some View {
        List {
            if let workout = store.activeWorkout {
                if workout.exerciseIDs.isEmpty {
                    Text("운동을 추가하세요.").foregroundStyle(.secondary)
                }
                ForEach(workout.exerciseIDs, id: \.self) { exerciseID in
                    Section(store.exercise(id: exerciseID)?.name ?? exerciseID) {
                        ForEach(Array(workout.sets(for: exerciseID).enumerated()), id: \.element.id) { index, set in
                            SetRow(index: index, set: set)
                        }
                        .onDelete { offsets in
                            let sets = workout.sets(for: exerciseID)
                            offsets.map { sets[$0].id }.forEach { store.removeSet(id: $0) }
                        }
                        Button("세트 추가") { addSetTarget = AddSetTarget(exerciseID: exerciseID) }
                    }
                }
                Section {
                    Button("운동 추가") { showingPicker = true }
                }
            } else {
                Text("진행 중인 운동이 없습니다.").foregroundStyle(.secondary)
            }
        }
        .navigationTitle(store.activeWorkout?.routineName ?? "운동 중")
        .toolbar {
            if store.activeWorkout != nil {
                ToolbarItem(placement: .confirmationAction) {
                    Button("완료") {
                        _ = try? store.finishWorkout()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .destructiveAction) {
                    Button("취소", role: .destructive) {
                        store.cancelWorkout()
                        dismiss()
                    }
                }
            }
        }
        .sheet(isPresented: $showingPicker) {
            ExercisePickerView(exercises: store.exercises,
                               excludedIDs: Set(store.activeWorkout?.exerciseIDs ?? [])) { exercise in
                try? store.addExercise(exercise.id)
            }
        }
        .sheet(item: $addSetTarget) { target in
            AddSetView(title: store.exercise(id: target.exerciseID)?.name ?? target.exerciseID) { weight, reps in
                try store.addSet(exerciseID: target.exerciseID, weight: weight, reps: reps)
            }
        }
    }
}

struct AddSetView: View {
    let title: String
    let onSave: (Double, Int) throws -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var weight: Double = 0
    @State private var reps: Int = 10
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                LabeledContent("무게 (kg)") {
                    TextField("0", value: $weight, format: .number)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                }
                Stepper("반복 \(reps)회", value: $reps, in: 1...100)
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") {
                        do {
                            try onSave(weight, reps)
                            dismiss()
                        } catch WorkoutLogError.invalidWeight {
                            errorMessage = "무게는 0 이상이어야 합니다."
                        } catch WorkoutLogError.invalidReps {
                            errorMessage = "반복 횟수는 1 이상이어야 합니다."
                        } catch {
                            errorMessage = "세트를 저장할 수 없습니다."
                        }
                    }
                }
            }
        }
    }
}
