import SwiftUI

/// Routine tab root: list saved routines, create new ones, start a workout from one.
struct RoutineListView: View {
    @State private var store: WorkoutStore
    @State private var showingNew = false

    init(store: WorkoutStore) {
        _store = State(initialValue: store)
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.routines) { routine in
                    NavigationLink {
                        RoutineDetailView(routine: routine, store: store)
                    } label: {
                        LabeledContent(routine.name, value: "\(routine.exerciseIDs.count)개 운동")
                    }
                }
                .onDelete { offsets in
                    offsets.map { store.routines[$0].id }.forEach { store.deleteRoutine(id: $0) }
                }
            }
            .overlay {
                if store.routines.isEmpty {
                    Text("저장된 루틴이 없습니다.").foregroundStyle(.secondary)
                }
            }
            .navigationTitle("루틴")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("새 루틴", systemImage: "plus") { showingNew = true }
                }
            }
            .sheet(isPresented: $showingNew) {
                NewRoutineView(store: store)
            }
        }
    }
}

struct RoutineDetailView: View {
    let routine: Routine
    let store: WorkoutStore
    @State private var showingWorkout = false
    @State private var errorMessage: String?

    var body: some View {
        List {
            Section("운동") {
                ForEach(routine.exerciseIDs, id: \.self) { id in
                    Text(store.exercise(id: id)?.name ?? id)
                }
            }
            Section {
                Button("이 루틴으로 시작") {
                    do {
                        try store.startWorkout(from: routine)
                        showingWorkout = true
                    } catch WorkoutLogError.workoutAlreadyActive {
                        errorMessage = "이미 진행 중인 운동이 있습니다. 먼저 완료하거나 취소하세요."
                    } catch {
                        errorMessage = "운동을 시작할 수 없습니다."
                    }
                }
                if let errorMessage {
                    Text(errorMessage).font(.footnote).foregroundStyle(.red)
                }
            }
        }
        .navigationTitle(routine.name)
        .navigationDestination(isPresented: $showingWorkout) {
            ActiveWorkoutView(store: store)
        }
    }
}

struct NewRoutineView: View {
    let store: WorkoutStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var exerciseIDs: [String] = []
    @State private var showingPicker = false

    var body: some View {
        NavigationStack {
            Form {
                TextField("루틴 이름", text: $name)
                Section("운동") {
                    ForEach(exerciseIDs, id: \.self) { id in
                        Text(store.exercise(id: id)?.name ?? id)
                    }
                    .onDelete { exerciseIDs.remove(atOffsets: $0) }
                    .onMove { exerciseIDs.move(fromOffsets: $0, toOffset: $1) }
                    Button("운동 추가") { showingPicker = true }
                }
            }
            .navigationTitle("새 루틴")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") {
                        if (try? store.addRoutine(name: name, exerciseIDs: exerciseIDs)) != nil { dismiss() }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || exerciseIDs.isEmpty)
                }
            }
            .sheet(isPresented: $showingPicker) {
                ExercisePickerView(exercises: store.exercises, excludedIDs: Set(exerciseIDs)) { exercise in
                    exerciseIDs.append(exercise.id)
                }
            }
        }
    }
}
