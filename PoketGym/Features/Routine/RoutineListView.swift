import SwiftUI

/// Routine tab: the weekly plan on top (split, schedule), then the routines.
struct RoutineListView: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    @State private var showingNew = false

    var body: some View {
        NavigationStack {
            PGScreen(title: "ROUTINE") {
                WeekPlanCard(store: store)
                HStack {
                    Text("내 루틴").font(PGFont.label).muted()
                    Spacer()
                    Text("\(store.routines.count)개").font(.system(size: 12, weight: .bold)).muted()
                }
                .padding(.top, 6)
                if store.routines.isEmpty {
                    VStack(spacing: 10) {
                        Image("Brand/silhouette").resizable().scaledToFit().frame(height: 90).opacity(0.14)
                        Text("위에서 분할을 고르거나 새 루틴을 만드세요").font(PGFont.bodyBold).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 24)
                }
                ForEach(store.routines) { routine in
                    NavigationLink {
                        RoutineDetailView(routine: routine, store: store)
                    } label: {
                        row(routine)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("routine.\(routine.name)")
                }
                Button { showingNew = true } label: { Label("새 루틴", systemImage: "plus") }
                    .buttonStyle(PGButtonStyle(kind: .secondary))
                    .padding(.top, 4)
                    .accessibilityIdentifier("routine.new")
            }
            .toolbar(.hidden, for: .navigationBar)
            #if DEBUG
            .navigationDestination(isPresented: .constant(ProcessInfo.processInfo.environment["PG_PUSH"] == "routine" && !store.routines.isEmpty)) {
                if let first = store.routines.first { RoutineDetailView(routine: first, store: store) }
            }
            #endif
        }
        .sheet(isPresented: $showingNew) {
            NewRoutineView(store: store).environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
    }

    private func row(_ routine: Routine) -> some View {
        HStack(spacing: 12) {
            MuscleFigure(levels: store.muscleLevels(for: routine), height: 58)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(routine.name).font(PGFont.title).lineLimit(1)
                    if routine.id == store.todayRoutine?.id { PGPill(title: "오늘") }
                }
                Text("\(routine.items.count)종목  \(routine.items.reduce(0) { $0 + $1.sets })세트").font(.system(size: 12, weight: .semibold)).lineLimit(1).muted()
                Text(exerciseNames(routine)).font(.system(size: 11)).muted().lineLimit(1).accessibilityHidden(true)
            }
            Spacer(minLength: 4)
            PGChevron()
        }
        .pgCard(padding: 12)
    }

    private func exerciseNames(_ routine: Routine) -> String {
        routine.exerciseIDs.compactMap { store.exercise(id: $0)?.displayName }.joined(separator: ", ")
    }
}

// MARK: - Routine editing

/// Exercises of a routine with target sets and reps, reorder and remove. Used by the detail and the new-routine screens.
struct RoutineItemsEditor: View {
    @Environment(\.theme) private var theme
    @Binding var items: [RoutineItem]
    let store: WorkoutStore

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 { Divider().overlay(.primary.opacity(0.12)) }
                row(index, item)
            }
            if items.isEmpty {
                Text("종목을 추가하세요").font(PGFont.caption).muted().frame(maxWidth: .infinity, minHeight: 50)
            }
        }
    }

    private func row(_ index: Int, _ item: RoutineItem) -> some View {
        let exercise = store.exercise(id: item.exerciseID)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                if let exercise { MuscleFigure(levels: exercise.thumbnailLevels, sides: exercise.figureSides, height: 38) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(exercise?.displayName ?? item.exerciseID).font(.system(size: 15, weight: .bold)).lineLimit(1)
                    if let exercise { Text(exercise.muscleSummary).font(.system(size: 11)).lineLimit(1).muted() }
                }
                Spacer(minLength: 4)
                iconButton("chevron.up", "위로") { move(index, by: -1) }.disabled(index == 0).opacity(index == 0 ? 0.25 : 1)
                iconButton("chevron.down", "아래로") { move(index, by: 1) }.disabled(index == items.count - 1).opacity(index == items.count - 1 ? 0.25 : 1)
                iconButton("xmark", "빼기") { items.remove(at: index) }
            }
            HStack(spacing: 10) {
                counter("세트", value: item.sets, range: 1...10) { items[index].sets = $0 }
                counter("횟수", value: item.reps, range: 1...50) { items[index].reps = $0 }
            }
        }
        .padding(.vertical, 10)
    }

    private func move(_ index: Int, by delta: Int) {
        let target = index + delta
        guard items.indices.contains(target) else { return }
        items.swapAt(index, target)
    }

    private func iconButton(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12, weight: .bold)).frame(width: 32, height: 32)
                .background(.primary.opacity(0.08), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func counter(_ title: String, value: Int, range: ClosedRange<Int>, set: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 6) {
            Text(title).font(.system(size: 12, weight: .bold)).muted().frame(width: 30, alignment: .leading)
            Button { set(max(value - 1, range.lowerBound)) } label: { Image(systemName: "minus").frame(width: 32, height: 32) }
                .accessibilityLabel("\(title) 빼기")
            Text("\(value)").font(.system(size: 16, weight: .black)).monospacedDigit().frame(minWidth: 26)
            Button { set(min(value + 1, range.upperBound)) } label: { Image(systemName: "plus").frame(width: 32, height: 32) }
                .accessibilityLabel("\(title) 더하기")
        }
        .font(.system(size: 12, weight: .bold))
        .buttonStyle(.plain)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
        .background(.primary.opacity(0.06), in: Capsule())
    }
}

struct RoutineDetailView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let routine: Routine
    let store: WorkoutStore
    @State private var errorMessage: String?
    @State private var renaming = false
    @State private var draftName = ""
    @State private var showingPicker = false
    @State private var confirmingDelete = false

    /// The stored version, so edits show right away.
    private var current: Routine { store.routines.first { $0.id == routine.id } ?? routine }

    private var items: Binding<[RoutineItem]> {
        Binding(get: { current.items }, set: { new in if !new.isEmpty { try? store.updateRoutine(id: routine.id, items: new) } })
    }

    var body: some View {
        let routine = current
        PGScreen {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    Button { startRename() } label: {
                        HStack(spacing: 6) {
                            Text(routine.name).font(.system(size: 26, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6)
                            Image(systemName: "pencil").font(.system(size: 15, weight: .bold)).opacity(0.5)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("루틴 이름 \(routine.name), 바꾸기")
                    .accessibilityIdentifier("routine.rename")
                    MetaLine(["\(routine.items.count)종목", "\(routine.items.reduce(0) { $0 + $1.sets })세트"])
                }
                Spacer()
                MuscleFigure(levels: store.muscleLevels(for: routine), height: 76)
            }
            Button(action: start) { Label("운동 시작", systemImage: "play.fill") }
                .buttonStyle(PGButtonStyle())
                .accessibilityIdentifier("routine.start")
            RoutineItemsEditor(items: items, store: store).pgCard(padding: 12)
            Button { showingPicker = true } label: { Label("종목 추가", systemImage: "plus") }
                .buttonStyle(PGButtonStyle(kind: .secondary))
                .accessibilityIdentifier("routine.addExercise")
            if let errorMessage { Text(errorMessage).font(PGFont.caption).foregroundStyle(.red) }
            Button("루틴 삭제", role: .destructive) { confirmingDelete = true }
                .font(.system(size: 13, weight: .bold)).foregroundStyle(.red)
                .frame(maxWidth: .infinity).padding(.top, 8)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
        .alert("루틴 이름", isPresented: $renaming) {
            TextField("이름", text: $draftName)
            Button("취소", role: .cancel) {}
            Button("저장") { try? store.updateRoutine(id: routine.id, name: draftName, items: nil) }
        }
        .confirmationDialog("\(routine.name) 루틴을 삭제할까요?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("삭제", role: .destructive) { store.deleteRoutine(id: routine.id); dismiss() }
        }
        .sheet(isPresented: $showingPicker) {
            ExercisePickerView(exercises: store.exercises, excludedIDs: Set(routine.exerciseIDs)) { exercise in
                try? store.updateRoutine(id: routine.id, items: current.items + [RoutineItem(exerciseID: exercise.id)])
            }
            .environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
    }

    private func startRename() {
        draftName = current.name
        renaming = true
    }

    private func start() {
        do {
            try store.startWorkout(from: current)
        } catch WorkoutLogError.workoutAlreadyActive {
            errorMessage = "진행 중인 운동을 먼저 마쳐 주세요"
        } catch {
            errorMessage = "운동을 시작할 수 없어요"
        }
    }
}

struct NewRoutineView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let store: WorkoutStore
    @State private var name = ""
    @State private var items: [RoutineItem] = []
    @State private var showingPicker = false

    private var canSave: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty && !items.isEmpty }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: PGMetric.gap) {
                        Text("새 루틴").font(PGFont.question)
                        TextField("루틴 이름", text: $name)
                            .font(.system(size: 17, weight: .bold))
                            .padding(.horizontal, 14).frame(height: 50)
                            .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .accessibilityIdentifier("newRoutine.name")
                        RoutineItemsEditor(items: $items, store: store)
                        Button { showingPicker = true } label: { Label("종목 추가", systemImage: "plus") }
                            .buttonStyle(PGButtonStyle(kind: .secondary))
                            .accessibilityIdentifier("newRoutine.addExercise")
                    }
                    .padding(PGMetric.screenPadding).padding(.bottom, 80)
                    .foregroundStyle(theme.text)
                }
                Button("저장") {
                    if let routine = try? store.addRoutine(name: name, exerciseIDs: items.map(\.exerciseID)) {
                        try? store.updateRoutine(id: routine.id, items: items)
                        dismiss()
                    }
                }
                .buttonStyle(PGButtonStyle())
                .disabled(!canSave)
                .opacity(canSave ? 1 : 0.4)
                .padding(.horizontal, PGMetric.screenPadding).padding(.bottom, 14)
                .accessibilityIdentifier("newRoutine.save")
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $showingPicker) {
            ExercisePickerView(exercises: store.exercises, excludedIDs: Set(items.map(\.exerciseID))) { items.append(RoutineItem(exerciseID: $0.id)) }
                .environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
    }
}

// MARK: - Weekly plan

/// The weekly plan. Pick a split (ready-made routines), then how to schedule it:
/// fixed weekdays (tap the days you go; routines fill them in order) or a continuous rotation
/// (each routine in turn, then rest days).
struct WeekPlanCard: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    @State private var pendingSplit: SplitTemplate?
    private let names = ["일", "월", "화", "수", "목", "금", "토"]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("주간 플랜").font(PGFont.label).muted()
                Spacer()
                Text(summary).font(.system(size: 12, weight: .bold)).lineLimit(1).muted()
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(SplitTemplate.allCases) { split in
                        Button { pendingSplit = split } label: {
                            Text(split.rawValue).font(.system(size: 13, weight: .bold)).lineLimit(1).fixedSize()
                                .padding(.horizontal, 14).frame(height: 34)
                                .background(.primary.opacity(0.08), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("split.\(split.rawValue)")
                    }
                }
            }
            PGSegment(options: [(PlanMode.weekday, "요일 고정"), (PlanMode.rotation, "연속 순환")],
                      selection: Binding(get: { store.planMode }, set: { store.setPlanMode($0) }), onCard: true)
            if store.planMode == .weekday { weekdayEditor } else { rotationEditor }
        }
        .pgCard(padding: 14)
        .confirmationDialog(pendingSplit.map { "\($0.rawValue) 기본 루틴으로 바꿀까요?" } ?? "",
                            isPresented: Binding(get: { pendingSplit != nil }, set: { if !$0 { pendingSplit = nil } }),
                            titleVisibility: .visible) {
            Button("바꾸기") { if let split = pendingSplit { store.applySplit(split) }; pendingSplit = nil }
            Button("취소", role: .cancel) { pendingSplit = nil }
        } message: {
            Text("지금 루틴 \(store.routines.count)개가 \(pendingSplit?.routines.count ?? 0)개의 기본 루틴으로 바뀌어요. 운동 기록은 그대로예요.")
        }
    }

    private var summary: String {
        switch store.planMode {
        case .weekday: store.trainingDays.isEmpty ? "요일을 골라 주세요" : "주 \(store.trainingDays.count)일"
        case .rotation: "\(store.routines.count)일 운동  \(store.rotationRestDays)일 휴식"
        }
    }

    /// Tap a day to train or rest on it; long-press a training day to pick its routine.
    private var weekdayEditor: some View {
        let today = Calendar.current.component(.weekday, from: .now)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { day in
                    let routine = store.plannedRoutine(weekday: day)
                    VStack(spacing: 6) {
                        Text(names[day - 1]).font(.system(size: 11, weight: .bold)).opacity(day == today ? 1 : 0.6)
                        Button { store.toggleTrainingDay(day) } label: {
                            slotBox(filled: routine != nil, isToday: day == today) {
                                if let routine {
                                    Text(String(routine.name.prefix(2))).font(.system(size: 12, weight: .black)).foregroundStyle(theme.cardColor)
                                } else {
                                    Image(systemName: "moon.fill").font(.system(size: 11)).opacity(0.3)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            ForEach(store.routines) { r in
                                Button { store.setPlan(routineID: r.id, weekday: day) } label: {
                                    Label(r.name, systemImage: routine?.id == r.id ? "checkmark" : "dumbbell")
                                }
                            }
                            Button(role: .destructive) { store.setPlan(routineID: nil, weekday: day) } label: { Label("쉬는 날", systemImage: "moon") }
                        }
                        .accessibilityLabel("\(names[day - 1])요일 \(routine?.name ?? "쉬는 날")")
                        .accessibilityHint("누르면 운동하는 날과 쉬는 날이 바뀌어요")
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            Text("요일을 누르면 운동과 휴식이 바뀌고, 길게 누르면 루틴을 고를 수 있어요")
                .font(.system(size: 11)).muted().lineLimit(1).minimumScaleFactor(0.8)
        }
    }

    /// Rotation: the cycle in order with a rest-day stepper, and the next seven days it produces.
    private var rotationEditor: some View {
        let upcoming = store.rotationDays(count: 7)
        let calendar = Calendar.current
        return VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(store.routines.enumerated()), id: \.element.id) { index, routine in
                        cycleChip("\(index + 1)  \(routine.name)", filled: true)
                        arrow
                    }
                    cycleChip(store.rotationRestDays == 0 ? "휴식 없음" : "휴식 \(store.rotationRestDays)일", filled: false)
                }
            }
            HStack(spacing: 10) {
                Text("한 바퀴 뒤 휴식").font(.system(size: 13, weight: .bold)).lineLimit(1)
                Spacer()
                stepper("minus") { store.setRotationRestDays(store.rotationRestDays - 1) }
                Text("\(store.rotationRestDays)일").font(.system(size: 15, weight: .black)).monospacedDigit().frame(width: 34)
                stepper("plus") { store.setRotationRestDays(store.rotationRestDays + 1) }
            }
            HStack(spacing: 6) {
                ForEach(Array(upcoming.enumerated()), id: \.offset) { offset, routine in
                    let date = calendar.date(byAdding: .day, value: offset, to: .now) ?? .now
                    VStack(spacing: 6) {
                        Text(offset == 0 ? "오늘" : names[calendar.component(.weekday, from: date) - 1])
                            .font(.system(size: 11, weight: .bold)).lineLimit(1).opacity(offset == 0 ? 1 : 0.6)
                        slotBox(filled: routine != nil, isToday: offset == 0) {
                            if let routine {
                                Text(String(routine.name.prefix(2))).font(.system(size: 12, weight: .black)).foregroundStyle(theme.cardColor)
                            } else {
                                Image(systemName: "moon.fill").font(.system(size: 11)).opacity(0.35)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(offset == 0 ? "오늘" : names[calendar.component(.weekday, from: date) - 1] + "요일") \(routine?.name ?? "쉬는 날")")
                }
            }
            Button("오늘부터 처음 루틴으로 다시 시작") { store.restartRotation() }
                .font(.system(size: 12, weight: .bold)).muted()
        }
    }

    private var arrow: some View { Image(systemName: "arrow.right").font(.system(size: 10, weight: .bold)).opacity(0.4) }

    private func cycleChip(_ title: String, filled: Bool) -> some View {
        Text(title).font(.system(size: 12, weight: .bold)).lineLimit(1).fixedSize()
            .padding(.horizontal, 12).frame(height: 30)
            .foregroundStyle(filled ? theme.cardColor : .primary)
            .background(filled ? AnyShapeStyle(theme.cardBar) : AnyShapeStyle(Color.primary.opacity(0.1)), in: Capsule())
    }

    private func stepper(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 13, weight: .bold)).frame(width: 36, height: 36)
                .background(.primary.opacity(0.12), in: Circle())
        }
        .buttonStyle(.plain)
    }

    private func slotBox<Content: View>(filled: Bool, isToday: Bool, @ViewBuilder _ content: () -> Content) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous).fill(filled ? theme.cardBar : Color.primary.opacity(0.08))
            content()
        }
        .frame(height: 44)
        .overlay { if isToday { RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(.primary.opacity(0.6), lineWidth: 1.5) } }
        .contentShape(Rectangle())
    }
}
