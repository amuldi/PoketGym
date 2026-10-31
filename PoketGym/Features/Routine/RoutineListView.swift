import SwiftUI

/// Routine tab: the weekly plan (which routine on which day), then the routines.
struct RoutineListView: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    @State private var showingNew = false
    @State private var showingPrograms = false
    @State private var openedRow: UUID?
    @State private var selected: Routine?
    @State private var pendingDelete: Routine?
    /// Pinned routines (UUIDs, comma separated). A display preference only: pinned ones list first.
    @AppStorage("pinnedRoutines") private var pinnedRaw = ""

    var body: some View {
        NavigationStack {
            PGScreen(title: "ROUTINE") {
                // Search, plan and routines sit closer than the page's usual section gap: one working area.
                VStack(alignment: .leading, spacing: 10) {
                librarySearch
                WeekPlanCard(store: store)
                VStack(alignment: .leading, spacing: PGMetric.gap) {
                    header
                    if store.routines.isEmpty {
                        Text("새 루틴을 만들어요")
                            .font(.pg(size: 13)).muted()
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
                    }
                    ForEach(sortedRoutines) { routine in
                        RoutineSwipeRow(id: routine.id, pinned: isPinned(routine), openID: $openedRow,
                                        onOpen: { selected = routine },
                                        onPin: { togglePin(routine) },
                                        onDelete: { pendingDelete = routine }) {
                            row(routine)
                        }
                        .accessibilityIdentifier("routine.\(routine.name)")
                    }
                }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $selected) { RoutineDetailView(routine: $0, store: store) }
            #if DEBUG
            .navigationDestination(isPresented: .constant(ProcessInfo.processInfo.environment["PG_PUSH"] == "routine" && !store.routines.isEmpty)) {
                if let first = store.routines.first { RoutineDetailView(routine: first, store: store) }
            }
            #endif
        }
        .sheet(isPresented: $showingNew) {
            NewRoutineView(store: store).environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
        .sheet(isPresented: $showingPrograms) {
            ProgramPickerView(store: store).environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
        .confirmationDialog(pendingDelete.map { "\($0.name) 루틴을 삭제할까요?" } ?? "",
                            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                            titleVisibility: .visible) {
            Button("삭제", role: .destructive) {
                if let routine = pendingDelete { setPinned(routine, false); store.deleteRoutine(id: routine.id) }
                pendingDelete = nil
            }
        }
    }

    private var pinnedIDs: Set<String> { Set(pinnedRaw.split(separator: ",").map(String.init)) }
    private func isPinned(_ routine: Routine) -> Bool { pinnedIDs.contains(routine.id.uuidString) }
    private func togglePin(_ routine: Routine) { setPinned(routine, !isPinned(routine)) }
    private func setPinned(_ routine: Routine, _ on: Bool) {
        var ids = pinnedIDs
        if on { ids.insert(routine.id.uuidString) } else { ids.remove(routine.id.uuidString) }
        pinnedRaw = ids.sorted().joined(separator: ",")
    }
    /// Pinned routines first; otherwise the stored order.
    private var sortedRoutines: [Routine] {
        store.routines.filter(isPinned) + store.routines.filter { !isPinned($0) }
    }

    /// The exercise library's entry, first thing on the tab: it looks like a search field and opens
    /// the library with the keyboard already up, so finding an exercise is one tap and typing.
    private var librarySearch: some View {
        NavigationLink { ExerciseLibraryView(exercises: store.exercises, store: store, autofocus: true) } label: {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").font(.pg(size: 15, weight: .bold)).opacity(0.5)
                Text("운동 라이브러리").font(.pg(size: 15, weight: .semibold)).opacity(0.6)
                Spacer(minLength: 4)
            }
            .padding(.horizontal, 14).frame(minHeight: 46)
            .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("운동 라이브러리 검색")
        .accessibilityIdentifier("routine.library")
    }

    /// "내 루틴 3" with the button to make a routine.
    private var header: some View {
        HStack(spacing: 8) {
            Text("내 루틴").font(PGFont.section)
            Text("\(store.routines.count)").font(.pg(size: 13, weight: .bold)).monospacedDigit().muted()
            Spacer()
            Button { showingPrograms = true } label: {
                Label("프로그램", systemImage: "list.star").font(.pg(size: 13, weight: .bold))
                    .padding(.horizontal, 12).frame(height: 32)
                    .background(.primary.opacity(0.12), in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("routine.programs")
            Button { showingNew = true } label: {
                Label("새 루틴", systemImage: "plus").font(.pg(size: 13, weight: .bold))
                    .padding(.horizontal, 12).frame(height: 32)
                    .foregroundStyle(theme.onActionFill)
                    .background(theme.actionFill, in: Capsule())
            }
            .buttonStyle(.plain)
                .accessibilityLabel("새 루틴")
                .accessibilityIdentifier("routine.new")
        }
    }

    private func row(_ routine: Routine) -> some View {
        let levels = store.muscleLevels(for: routine)
        return HStack(spacing: 12) {
            // Front and back together, so every worked muscle shows (a push day hits chest on the
            // front and triceps on the back). Short enough to keep the row compact.
            MuscleFigure(levels: levels, sides: [.front, .back], height: 72)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(routine.name).font(PGFont.title).lineLimit(1)
                    if isPinned(routine) { Image(systemName: "pin.fill").font(.pg(size: 12, weight: .bold)).opacity(0.6) }
                    // Without a plan, "오늘" would read as planned; the routine is just next in turn.
                    if routine.id == store.todayRoutine?.id { PGPill(title: store.hasWeekPlan ? "오늘" : "다음 차례") }
                }
                HStack(spacing: 8) {
                    MuscleChips(muscles: levels.mainMuscles())
                    MetaLine(["\(routine.items.count)종목", "\(routine.items.reduce(0) { $0 + $1.sets })세트"])
                }
            }
            Spacer(minLength: 4)
            PGChevron()
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
    }
}

// MARK: - Routine editing

private struct CardFramesKey: PreferenceKey {
    static let defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) { value.merge(nextValue()) { $1 } }
}

/// Exercises of a routine, one card each: the muscles it works, its name, and sets and reps with a
/// small stepper. The add button sits on top; order is changed by pressing a card (or its arrows) and dragging it up or down, and a swipe to the left reveals the trash.
/// Used by the detail and the new-routine screens.
struct RoutineItemsEditor: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var items: [RoutineItem]
    let store: WorkoutStore
    let addIdentifier: String
    let onAdd: () -> Void
    /// The card being dragged, where it started, and how far the finger has moved.
    @State private var draggingID: String?
    @State private var dragStartMidY: CGFloat = 0
    @State private var dragTranslation: CGFloat = 0
    @State private var frames: [String: CGRect] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button(action: onAdd) { Label("종목 추가", systemImage: "plus") }
                .buttonStyle(PGButtonStyle(kind: .secondary, height: 44))
                .accessibilityIdentifier(addIdentifier)
            if items.isEmpty {
                Text("종목을 추가하세요").font(PGFont.caption).muted().frame(maxWidth: .infinity, minHeight: 50)
            }
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                let lifted = draggingID == item.id
                // The frame is read from this wrapper, outside the card's own offset, so it is where the
                // card sits in the list and not where the finger has carried it.
                VStack(spacing: 0) {
                    SwipeDeleteRow(suspended: draggingID != nil, onDelete: { items.removeAll { $0.id == item.id } }) {
                        card(index, item)
                    }
                        .accessibilityAction(named: "위로 이동") { move(index, by: -1) }
                        .accessibilityAction(named: "아래로 이동") { move(index, by: 1) }
                        // Press and hold lifts the card; drag it up or down and the others make room.
                        .scaleEffect(lifted ? 1.03 : 1)
                        .shadow(color: .black.opacity(lifted ? 0.3 : 0), radius: 12, y: 6)
                        .offset(y: lifted ? dragTranslation - ((frames[item.id]?.midY ?? dragStartMidY) - dragStartMidY) : 0)
                        .gesture(reorderGesture(item.id))
                }
                .background(GeometryReader { proxy in
                    Color.clear.preference(key: CardFramesKey.self, value: [item.id: proxy.frame(in: .named("routineItems"))])
                })
                .zIndex(lifted ? 1 : 0)
            }
        }
        .coordinateSpace(name: "routineItems")
        .onPreferenceChange(CardFramesKey.self) { frames = $0 }
        .sensoryFeedback(.impact(weight: .medium), trigger: draggingID) { _, new in new != nil }
        .sensoryFeedback(.selection, trigger: items.map(\.id))
        .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: items.map(\.id))
    }

    private func card(_ index: Int, _ item: RoutineItem) -> some View {
        let exercise = store.exercise(id: item.exerciseID)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                if let exercise {
                    let levels = exercise.thumbnailLevels
                    MuscleFigure(levels: levels, sides: MuscleFigure.mainSide(levels), height: 84)
                        .frame(width: 56, height: 84)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(exercise?.displayName ?? item.exerciseID).font(.pg(size: 15, weight: .bold)).lineLimit(2)
                    if let exercise { Text(exercise.muscleSummary).font(.pg(size: 12)).lineLimit(1).muted() }
                    // Says the card can be moved: press anywhere on it and drag up or down.
                    Image(systemName: "arrow.up.arrow.down").font(.pg(size: 15, weight: .bold)).opacity(0.55)
                        .frame(width: 44, height: 36, alignment: .leading).contentShape(Rectangle())
                        .accessibilityLabel("순서 바꾸기")
                        .accessibilityIdentifier("routine.reorder.\(item.id)")
                }
                Spacer(minLength: 4)
                VStack(spacing: 4) {
                    stepper("세트", value: item.sets, range: 1...10) { items[index].sets = $0 }
                    stepper("횟수", value: item.reps, range: 1...50) { items[index].reps = $0 }
                }
            }
            // Most items follow last time's weight; the line appears only once a target is set.
            if item.weightKg != nil { weightCounter(index, item) }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
    }

    /// "세트 − 3 +": a labeled stepper that is always visible, so a value is one tap away.
    private func stepper(_ title: String, value: Int, range: ClosedRange<Int>, set: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 0) {
            Text(title).font(.pg(size: 11, weight: .bold)).muted().frame(width: 32, alignment: .leading).padding(.leading, 8)
            stepButton("minus", label: "\(title) 빼기", enabled: value > range.lowerBound) { set(max(value - 1, range.lowerBound)) }
            Text("\(value)").font(.pg(size: 15, weight: .black)).monospacedDigit().frame(minWidth: 26)
                .accessibilityLabel("\(title) \(value)")
            stepButton("plus", label: "\(title) 더하기", enabled: value < range.upperBound) { set(min(value + 1, range.upperBound)) }
        }
        .frame(height: 36)
        .background(.primary.opacity(0.1), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func stepButton(_ symbol: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.pg(size: 13, weight: .bold)).frame(width: 34, height: 36).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(enabled ? 1 : 0.3)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    private func reorderGesture(_ id: String) -> some Gesture {
        LongPressGesture(minimumDuration: 0.3)
            .sequenced(before: DragGesture(coordinateSpace: .named("routineItems")))
            .onChanged { value in
                guard case .second(true, let drag) = value else { return }
                if draggingID != id {
                    draggingID = id
                    dragStartMidY = frames[id]?.midY ?? 0
                    dragTranslation = 0
                }
                guard let drag else { return }
                dragTranslation = drag.translation.height
                let center = dragStartMidY + drag.translation.height
                guard let from = items.firstIndex(where: { $0.id == id }),
                      let to = items.firstIndex(where: { $0.id != id && (frames[$0.id].map { $0.minY...$0.maxY ~= center } ?? false) }),
                      to != from else { return }
                withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) {
                    items.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
                }
            }
            .onEnded { _ in
                withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) { draggingID = nil; dragTranslation = 0 }
            }
    }

    /// Last time's heaviest working set of the item's exercise.
    private func lastTopSet(_ item: RoutineItem) -> Double? {
        store.sessions.lazy.compactMap { $0.sets.filter { $0.exerciseID == item.exerciseID && !$0.isWarmup }.map(\.weight).max() }.first
    }

    /// Target weight in the user's unit, set from the row menu (starting at last time's top set).
    /// Clearing it goes back to last time's weight and folds the line away.
    private func weightCounter(_ index: Int, _ item: RoutineItem) -> some View {
        let unit = WeightUnit.current
        let last = lastTopSet(item)
        let base = unit.display(item.weightKg ?? last ?? 0)
        let set = { (value: Double) in items[index].weightKg = unit.kg(from: max((value / unit.step).rounded() * unit.step, 0)) }
        return HStack(spacing: 6) {
            Text("무게").font(.pg(size: 12, weight: .bold)).muted().frame(width: 30, alignment: .leading)
            Button { set(base - unit.step) } label: { Image(systemName: "minus").frame(width: 32, height: 32) }
                .accessibilityLabel("목표 무게 빼기")
            Group {
                if let target = item.weightKg {
                    Text(target.kgText).font(.pg(size: 16, weight: .black)).monospacedDigit()
                } else {
                    Text(last.map { "지난번 \($0.kgText)" } ?? "지난번 무게").font(.pg(size: 13, weight: .bold)).muted()
                }
            }
            .lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity)
            Button { set(base + unit.step) } label: { Image(systemName: "plus").frame(width: 32, height: 32) }
                .accessibilityLabel("목표 무게 더하기")
            if item.weightKg != nil {
                Button { items[index].weightKg = nil } label: { Image(systemName: "xmark.circle.fill").opacity(0.4).frame(width: 28, height: 32) }
                    .accessibilityLabel("목표 무게 지우고 지난번 무게 쓰기")
            }
        }
        .font(.pg(size: 12, weight: .bold))
        .buttonStyle(.plain)
        .padding(.horizontal, 6)
        .background(.primary.opacity(0.06), in: Capsule())
    }

    private func move(_ index: Int, by delta: Int) {
        let target = index + delta
        guard items.indices.contains(target) else { return }
        items.swapAt(index, target)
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
            VStack(alignment: .leading, spacing: 6) {
                    Button { startRename() } label: {
                        HStack(spacing: 6) {
                            Text(routine.name).font(.pg(size: 26, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6)
                            Image(systemName: "pencil").font(.pg(size: 15, weight: .bold)).opacity(0.5)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("루틴 이름 \(routine.name), 바꾸기")
                    .accessibilityIdentifier("routine.rename")
                    MetaLine(["\(routine.items.count)종목", "\(routine.items.reduce(0) { $0 + $1.sets })세트"])
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // Start and the exercise list sit close, as one block, under the page's wider section gap.
            VStack(spacing: 12) {
                Button(action: start) { Label("운동 시작", systemImage: "play.fill") }
                    .buttonStyle(PGButtonStyle())
                    .accessibilityIdentifier("routine.start")
                RoutineItemsEditor(items: items, store: store, addIdentifier: "routine.addExercise") { showingPicker = true }
            }
            if let errorMessage { Text(errorMessage).font(PGFont.caption).foregroundStyle(.red) }
            Button("루틴 삭제", role: .destructive) { confirmingDelete = true }
                .font(.pg(size: 13, weight: .bold)).foregroundStyle(.red)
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
            ExercisePickerView(exercises: store.exercises, excludedIDs: Set(routine.exerciseIDs), store: store) { exercise in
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
                            .font(.pg(size: 17, weight: .bold))
                            .padding(.horizontal, 14).frame(height: 50)
                            .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .accessibilityIdentifier("newRoutine.name")
                        RoutineItemsEditor(items: $items, store: store, addIdentifier: "newRoutine.addExercise") { showingPicker = true }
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
            ExercisePickerView(exercises: store.exercises, excludedIDs: Set(items.map(\.exerciseID)), store: store) { items.append(RoutineItem(exerciseID: $0.id)) }
                .environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
    }
}

// MARK: - Weekly plan

/// The weekly plan in one card: one line saying what the plan does and a strip of seven days.
/// In 요일 고정 a day is tapped to pick its routine (or rest); in 순환 the strip previews the
/// coming week. How the plan works (the mode, rest days, restart) lives in a sheet behind 방식,
/// since it is set once and rarely touched.
struct WeekPlanCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.surfaceStyle) private var surface
    let store: WorkoutStore
    private let names = ["일", "월", "화", "수", "목", "금", "토"]
    @State private var showingSettings = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("주간 플랜").font(PGFont.section)
                Spacer()
                Button { showingSettings = true } label: {
                    HStack(spacing: 4) {
                        Text(store.planMode == .weekday ? "요일 고정" : "순환")
                        Image(systemName: "chevron.right").font(.pg(size: 10, weight: .bold))
                    }
                    .font(.pg(size: 12, weight: .bold)).opacity(0.7)
                    .frame(minHeight: 32).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("플랜 방식 \(store.planMode == .weekday ? "요일 고정" : "순환"), 바꾸기")
                .accessibilityIdentifier("plan.settings")
            }
            Text(caption).font(.pg(size: 12)).lineLimit(1).minimumScaleFactor(0.85).muted()
            if store.planMode == .weekday { weekdayStrip } else { rotationStrip }
        }
        .pgCard()
        #if DEBUG
        .onAppear { if ProcessInfo.processInfo.environment["PG_SHEET"] == "plan" { showingSettings = true } }
        #endif
        .sheet(isPresented: $showingSettings) {
            PlanSettingsSheet(store: store).environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
    }

    /// What the selected mode does, in one line, plus the current state.
    private var caption: String {
        switch store.planMode {
        case .weekday:
            store.trainingDays.isEmpty ? "요일을 눌러 루틴을 정해요" : "주 \(store.trainingDays.count)일  요일을 눌러 루틴을 바꿔요"
        case .rotation:
            (store.routines.flatMap { [Self.short($0.name)] + (store.restAfter($0) > 0 ? ["휴식 \(store.restAfter($0))일"] : []) }
                + (store.routines.last.map { store.restAfter($0) == 0 } ?? true ? ["다시 처음"] : [])).joined(separator: " → ")
        }
    }

    // MARK: 요일 고정

    /// Monday first. Each day opens a menu: every routine, or rest.
    private var weekdayStrip: some View {
        let today = Calendar.current.component(.weekday, from: .now)
        return HStack(spacing: 6) {
            ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { day in
                let routine = store.plannedRoutine(weekday: day)
                Menu {
                    ForEach(store.routines) { r in
                        Button { store.setPlan(routineID: r.id, weekday: day) } label: {
                            if routine?.id == r.id { Label(r.name, systemImage: "checkmark") } else { Text(r.name) }
                        }
                    }
                    Divider()
                    Button { store.setPlan(routineID: nil, weekday: day) } label: {
                        if routine == nil { Label("쉬는 날", systemImage: "checkmark") } else { Text("쉬는 날") }
                    }
                } label: {
                    dayCell(names[day - 1], routine: routine, isToday: day == today, undecided: store.weekPlan.isEmpty)
                }
                .accessibilityLabel("\(names[day - 1])요일 \(routine?.name ?? "쉬는 날")")
                .accessibilityHint("눌러서 루틴 고르기")
                .accessibilityIdentifier("plan.day.\(day)")
            }
        }
    }

    // MARK: 순환

    /// The coming seven days the rotation produces, today first.
    private var rotationStrip: some View {
        let upcoming = store.rotationDays(count: 7)
        let calendar = Calendar.current
        return HStack(spacing: 6) {
            ForEach(Array(upcoming.enumerated()), id: \.offset) { offset, routine in
                let date = calendar.date(byAdding: .day, value: offset, to: .now) ?? .now
                let label = offset == 0 ? "오늘" : names[calendar.component(.weekday, from: date) - 1]
                dayCell(label, routine: routine, isToday: offset == 0)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(offset == 0 ? "오늘" : label + "요일") \(routine?.name ?? "쉬는 날")")
            }
        }
    }


    // MARK: Pieces

    /// Progress color inside the card, picked against whatever the card sits on.
    private var fill: Color { surface == .flat ? theme.bgBar : theme.cardBar }
    private var onFill: Color { Color(hex: theme.textHex(on: fillHex)) }
    private var fillHex: UInt32 {
        let backdrop = surface == .flat ? theme.background : theme.card
        return Theme.contrast(theme.accent, backdrop) >= 2.8 ? theme.accent : theme.textHex(on: backdrop)
    }

    /// Weekday (or 오늘) over the routine's short name; rest days are quiet, today is outlined.
    /// `undecided`: nothing is planned yet, so empty days show a dashed outline and a + to invite a
    /// tap, rather than claiming a rest day or a bare dash.
    private func dayCell(_ label: String, routine: Routine?, isToday: Bool, undecided: Bool = false) -> some View {
        VStack(spacing: 3) {
            Text(label).font(.pg(size: 11, weight: .bold)).opacity(routine == nil ? 0.6 : 0.85)
            Group {
                if routine == nil, undecided {
                    Image(systemName: "plus").font(.pg(size: 11, weight: .bold))
                } else {
                    Text(routine.map { Self.short($0.name) } ?? "휴식")
                        .font(.pg(size: 12, weight: routine == nil ? .semibold : .black))
                        .lineLimit(1).minimumScaleFactor(0.6)
                }
            }
            .opacity(routine == nil ? 0.45 : 1)
        }
        .frame(maxWidth: .infinity).frame(height: 54)
        .foregroundStyle(routine == nil ? AnyShapeStyle(.primary) : AnyShapeStyle(onFill))
        .background(routine == nil ? AnyShapeStyle(.primary.opacity(undecided ? 0 : 0.06)) : AnyShapeStyle(fill),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            if routine == nil, undecided, !isToday {
                RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.primary.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
        }
        .overlay {
            if isToday { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.primary.opacity(0.8), lineWidth: 2) }
        }
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    /// A routine's name shortened for a day cell: "가슴과 삼두" → "가슴", "등과 이두" → "등", "하체" → "하체".
    static func short(_ name: String) -> String {
        guard var first = name.split(separator: " ").first.map(String.init) else { return name }
        if first.count > 1, let last = first.last, last == "과" || last == "와" { first.removeLast() }
        return first
    }
}

/// How the weekly plan works, set once: fixed weekdays or a rotation, and for a rotation the rest
/// days after each round and a restart from today.
struct PlanSettingsSheet: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let store: WorkoutStore
    @State private var height: CGFloat = 300

    var body: some View {
        VStack(alignment: .leading, spacing: PGMetric.gap) {
            VStack(spacing: 0) {
                option(.weekday, "요일 고정", "월요일은 가슴, 수요일은 등처럼 요일마다 루틴을 정해요")
                Divider().overlay(.primary.opacity(0.12))
                option(.rotation, "순환", "요일과 상관없이 운동한 날 기준으로 루틴을 순서대로 돌려요")
            }
            .pgCard(padding: 12)
            if store.planMode == .rotation {
                VStack(spacing: 0) {
                    // One row per routine, in rotation order: how many rest days follow it.
                    ForEach(Array(store.routines.enumerated()), id: \.element.id) { index, routine in
                        if index > 0 { Divider().overlay(.primary.opacity(0.12)) }
                        PGRow("\(routine.name) 뒤 휴식") {
                            HStack(spacing: 8) {
                                stepper("minus", label: "\(routine.name) 뒤 휴식 하루 줄이기") { store.setRestAfter(routineID: routine.id, days: store.restAfter(routine) - 1) }
                                Text("\(store.restAfter(routine))일").font(.pg(size: 15, weight: .black)).monospacedDigit().frame(minWidth: 30)
                                stepper("plus", label: "\(routine.name) 뒤 휴식 하루 늘리기") { store.setRestAfter(routineID: routine.id, days: store.restAfter(routine) + 1) }
                            }
                        }
                    }
                    Divider().overlay(.primary.opacity(0.12))
                    Button { store.restartRotation(); dismiss() } label: {
                        PGRow("오늘부터 첫 루틴으로 다시 시작") { PGChevron() }
                    }
                    .buttonStyle(.plain)
                }
                .pgCard(padding: 12)
            }
        }
        .padding(.horizontal, PGMetric.screenPadding).padding(.top, 20).padding(.bottom, 12)
        .foregroundStyle(theme.text)
        // The sheet is as tall as its content; closing is a swipe down or a tap outside it.
        .fixedSize(horizontal: false, vertical: true)
        .background(GeometryReader { proxy in Color.clear.onAppear { height = proxy.size.height }.onChange(of: proxy.size.height) { height = proxy.size.height } })
        .frame(maxHeight: .infinity, alignment: .top)
        .background(theme.bg.ignoresSafeArea())
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
        .animation(.snappy, value: store.planMode)
    }

    private func option(_ mode: PlanMode, _ title: String, _ detail: String) -> some View {
        let on = store.planMode == mode
        return Button { store.setPlanMode(mode) } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.pg(size: 20)).opacity(on ? 1 : 0.35)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.pg(size: 15, weight: .bold))
                    Text(detail).font(.pg(size: 12)).muted().fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 10).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: on)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("plan.\(mode == .weekday ? "weekday" : "rotation")")
    }

    private func stepper(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.pg(size: 12, weight: .bold)).frame(width: 30, height: 30)
                .background(.primary.opacity(0.1), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
