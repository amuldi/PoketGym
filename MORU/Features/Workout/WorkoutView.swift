import SwiftUI

/// Workout tab root: active workout, history, and exercise library entry.
struct WorkoutView: View {
    @State private var store: WorkoutStore
    @State private var errorMessage: String?

    init(store: WorkoutStore) {
        _store = State(initialValue: store)
    }

    /// Legacy convenience: creates a store seeded with the given sessions.
    init(sessions: [WorkoutSession]) {
        _store = State(initialValue: WorkoutStore(sessions: sessions))
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if let active = store.activeWorkout {
                        NavigationLink {
                            ActiveWorkoutView(store: store)
                        } label: {
                            LabeledContent(active.routineName ?? "진행 중인 운동",
                                           value: "\(active.sets.count) 세트")
                        }
                    } else {
                        Button("빈 운동 시작") {
                            do { try store.startWorkout() } catch { errorMessage = "운동을 시작할 수 없습니다." }
                        }
                    }
                }

                Section("운동 기록") {
                    if store.sessions.isEmpty {
                        Text("기록이 없습니다.").foregroundStyle(.secondary)
                    }
                    ForEach(store.sessions) { session in
                        NavigationLink {
                            SessionDetailView(session: session, store: store)
                        } label: {
                            LabeledContent(session.date.formatted(date: .abbreviated, time: .omitted),
                                           value: "\(session.sets.count) 세트")
                        }
                    }
                    .onDelete { offsets in
                        let ids = offsets.map { store.sessions[$0].id }
                        ids.forEach { store.deleteSession(id: $0) }
                    }
                }

                Section {
                    NavigationLink("운동 라이브러리") {
                        ExerciseLibraryView(exercises: store.exercises)
                    }
                }
            }
            .navigationTitle("운동")
            .alert("오류", isPresented: Binding(get: { errorMessage != nil },
                                               set: { if !$0 { errorMessage = nil } })) {
                Button("확인", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }
}

struct SessionDetailView: View {
    let session: WorkoutSession
    let store: WorkoutStore

    var body: some View {
        List {
            ForEach(WorkoutStore.groupedByExercise(session.sets), id: \.exerciseID) { group in
                Section(store.exercise(id: group.exerciseID)?.name ?? group.exerciseID) {
                    ForEach(Array(group.sets.enumerated()), id: \.element.id) { index, set in
                        SetRow(index: index, set: set)
                    }
                }
            }
        }
        .navigationTitle(session.date.formatted(date: .abbreviated, time: .omitted))
    }
}

struct SetRow: View {
    let index: Int
    let set: WorkoutSet

    var body: some View {
        LabeledContent("\(index + 1) 세트",
                       value: "\(set.weight.formatted(.number.precision(.fractionLength(0...1)))) kg × \(set.reps)회")
    }
}
