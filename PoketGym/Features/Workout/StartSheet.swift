import SwiftUI

/// Opened by the center tab button: today's routine first, other routines, or an empty workout.
struct StartSheet: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    let onStarted: () -> Void
    @State private var errorMessage: String?
    /// Height of the list as laid out, so the sheet is as tall as its routines and no taller.
    @State private var contentHeight: CGFloat = 0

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
                        Button("빈 운동으로 시작") { start(nil) }
                            .buttonStyle(PGButtonStyle(kind: .secondary))
                            .accessibilityIdentifier("start.empty")
                        if let errorMessage { Text(errorMessage).font(PGFont.caption).foregroundStyle(.red) }
                    }
                    .padding(PGMetric.screenPadding)
                    .foregroundStyle(theme.text)
                    .background(GeometryReader { proxy in
                        Color.clear.onAppear { contentHeight = proxy.size.height }
                            .onChange(of: proxy.size.height) { _, new in contentHeight = new }
                    })
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        // A little room under the content; past a screenful the list scrolls in the large detent.
        .presentationDetents(contentHeight > 0 ? [.height(contentHeight + 8), .large] : [.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var orderedRoutines: [Routine] {
        guard let today = store.todayRoutine else { return store.routines }
        return [today] + store.routines.filter { $0.id != today.id }
    }

    /// Every row does the same thing (starts that routine), so every row ends the same way.
    private func row(_ routine: Routine, isToday: Bool) -> some View {
        let levels = store.muscleLevels(for: routine)
        let first = routine.exerciseIDs.first.flatMap { store.exercise(id: $0)?.displayName }
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(routine.name).font(.pg(size: 15, weight: .bold))
                    if isToday { PGPill(title: "오늘") }
                }
                HStack(spacing: 8) {
                    MuscleChips(muscles: levels.mainMuscles())
                    MetaLine(["\(routine.exerciseIDs.count)종목"] + (first.map { ["\($0)부터"] } ?? []))
                }
            }
            Spacer()
            Image(systemName: "play.fill").font(.pg(size: 13, weight: .bold)).opacity(0.6)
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
