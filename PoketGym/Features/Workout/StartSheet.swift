import SwiftUI

/// Opened by the center tab button: today's routine first, other routines, or an empty workout.
struct StartSheet: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    let onStarted: () -> Void
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ZStack {
                theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: PGMetric.gap) {
                        Text("운동 시작").font(PGFont.question)
                        VStack(spacing: 0) {
                            ForEach(Array(orderedRoutines.enumerated()), id: \.element.id) { index, routine in
                                if index > 0 { Divider().overlay(.primary.opacity(0.12)) }
                                Button { start(routine) } label: { row(routine, isToday: routine.id == store.todayRoutine?.id) }
                                    .buttonStyle(.plain)
                            }
                        }
                        .pgCard(padding: 10)
                        .accessibilityIdentifier("start.routines")
                        Button("빈 운동") { start(nil) }
                            .buttonStyle(PGButtonStyle(kind: .secondary))
                            .accessibilityIdentifier("start.empty")
                        NavigationLink {
                            ExerciseLibraryView(exercises: store.exercises)
                        } label: {
                            HStack { Text("운동 라이브러리"); Spacer(); PGChevron() }
                                .font(.system(size: 14, weight: .semibold))
                                .padding(.horizontal, 6).frame(minHeight: 44)
                        }
                        .accessibilityIdentifier("start.library")
                        if let errorMessage { Text(errorMessage).font(PGFont.caption).foregroundStyle(.red) }
                    }
                    .padding(PGMetric.screenPadding)
                    .foregroundStyle(theme.text)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var orderedRoutines: [Routine] {
        guard let today = store.todayRoutine else { return store.routines }
        return [today] + store.routines.filter { $0.id != today.id }
    }

    private func row(_ routine: Routine, isToday: Bool) -> some View {
        HStack(spacing: 12) {
            MuscleFigure(levels: store.muscleLevels(for: routine), sides: [.front], height: 48)
            VStack(alignment: .leading, spacing: 3) {
                Text(routine.name).font(.system(size: 15, weight: .bold))
                MetaLine(["\(routine.exerciseIDs.count)종목"])
            }
            Spacer()
            if isToday { PGPill(title: "시작") } else { PGChevron() }
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }

    private func start(_ routine: Routine?) {
        do {
            if let routine { try store.startWorkout(from: routine) } else { try store.startWorkout() }
            onStarted()
        } catch WorkoutLogError.workoutAlreadyActive {
            onStarted()
        } catch {
            errorMessage = "운동을 시작할 수 없어요"
        }
    }
}
