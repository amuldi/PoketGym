import SwiftUI

/// Routine tab: the weekly plan (which routine on which day), then the routines.
struct RoutineListView: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    @State private var showingNew = false
    @State private var pendingSplit: SplitTemplate?

    var body: some View {
        NavigationStack {
            PGScreen(title: "ROUTINE") {
                WeekPlanCard(store: store)
                VStack(alignment: .leading, spacing: PGMetric.gap) {
                    header
                    if store.routines.isEmpty {
                        Text("프로그램에서 분할을 고르거나 새 루틴을 만들어요")
                            .font(.pg(size: 13)).muted()
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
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
                }
                // The one place for the exercise library: it is where routines are built.
                NavigationLink { ExerciseLibraryView(exercises: store.exercises) } label: {
                    HStack {
                        Text("운동 라이브러리").font(.pg(size: 14, weight: .semibold))
                        Spacer()
                        Text("\(store.exercises.count)종목").font(.pg(size: 12)).monospacedDigit().muted()
                        PGChevron()
                    }
                    .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("routine.library")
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
        .confirmationDialog(pendingSplit.map { "\($0.rawValue) 기본 루틴으로 바꿀까요?" } ?? "",
                            isPresented: Binding(get: { pendingSplit != nil }, set: { if !$0 { pendingSplit = nil } }),
                            titleVisibility: .visible) {
            Button("바꾸기", role: .destructive) { if let split = pendingSplit { store.applySplit(split) }; pendingSplit = nil }
            Button("취소", role: .cancel) { pendingSplit = nil }
        } message: {
            Text("지금 루틴 \(store.routines.count)개가 \(pendingSplit?.routines.count ?? 0)개의 기본 루틴으로 바뀌어요. 운동 기록은 그대로예요.")
        }
    }

    /// "내 루틴 3" with the two ways to add routines: load a ready-made split, or make one.
    private var header: some View {
        HStack(spacing: 8) {
            Text("내 루틴").font(PGFont.section)
            Text("\(store.routines.count)").font(.pg(size: 13, weight: .bold)).monospacedDigit().muted()
            Spacer()
            Menu {
                ForEach(SplitTemplate.allCases) { split in
                    Button { pendingSplit = split } label: {
                        Text("\(split.rawValue)  \(split.routines.map(\.name).joined(separator: ", "))")
                    }
                    .accessibilityIdentifier("split.\(split.rawValue)")
                }
            } label: {
                Label("프로그램", systemImage: "square.and.arrow.down").font(.pg(size: 13, weight: .bold))
                    .padding(.horizontal, 12).frame(height: 32)
                    .background(.primary.opacity(0.1), in: Capsule())
            }
            .accessibilityIdentifier("routine.loadSplit")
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
            // The side of the body this routine works hardest, big enough to read at a glance.
            MuscleFigure(levels: levels, sides: MuscleFigure.mainSide(levels), height: 104)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(routine.name).font(PGFont.title).lineLimit(1)
                    if routine.id == store.todayRoutine?.id { PGPill(title: "오늘") }
                }
                HStack(spacing: 8) {
                    MuscleChips(muscles: levels.mainMuscles())
                    MetaLine(["\(routine.items.count)종목", "\(routine.items.reduce(0) { $0 + $1.sets })세트"])
                }
            }
            Spacer(minLength: 4)
            PGChevron()
        }
        .padding(12)
        .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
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
                VStack(alignment: .leading, spacing: 2) {
                    Text(exercise?.displayName ?? item.exerciseID).font(.pg(size: 15, weight: .bold)).lineLimit(1)
                    if let exercise { Text(exercise.muscleSummary).font(.pg(size: 11)).lineLimit(1).muted() }
                }
                Spacer(minLength: 4)
                // Order and removal tucked into one menu, instead of three round buttons on every row.
                Menu {
                    if item.weightKg == nil {
                        Button { items[index].weightKg = lastTopSet(item) ?? WeightUnit.current.kg(from: WeightUnit.current.barWeight) } label: {
                            Label("목표 무게 정하기", systemImage: "scalemass")
                        }
                    }
                    if index > 0 { Button { move(index, by: -1) } label: { Label("위로", systemImage: "arrow.up") } }
                    if index < items.count - 1 { Button { move(index, by: 1) } label: { Label("아래로", systemImage: "arrow.down") } }
                    Button(role: .destructive) { items.remove(at: index) } label: { Label("종목 빼기", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis").font(.pg(size: 15, weight: .bold))
                        .frame(width: 36, height: 36).contentShape(Rectangle())
                }
                .accessibilityLabel("\(exercise?.displayName ?? "종목") 메뉴")
            }
            HStack(spacing: 10) {
                counter("세트", value: item.sets, range: 1...10) { items[index].sets = $0 }
                counter("회", value: item.reps, range: 1...50) { items[index].reps = $0 }
            }
            // Most items follow last time's weight; the line appears only once a target is set.
            if item.weightKg != nil { weightCounter(index, item) }
        }
        .padding(.vertical, 10)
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

    private func counter(_ title: String, value: Int, range: ClosedRange<Int>, set: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 6) {
            Text(title).font(.pg(size: 12, weight: .bold)).muted().frame(width: 30, alignment: .leading)
            Button { set(max(value - 1, range.lowerBound)) } label: { Image(systemName: "minus").frame(width: 32, height: 32) }
                .accessibilityLabel("\(title) 빼기")
            Text("\(value)").font(.pg(size: 16, weight: .black)).monospacedDigit().frame(minWidth: 26)
            Button { set(min(value + 1, range.upperBound)) } label: { Image(systemName: "plus").frame(width: 32, height: 32) }
                .accessibilityLabel("\(title) 더하기")
        }
        .font(.pg(size: 12, weight: .bold))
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
                            Text(routine.name).font(.pg(size: 26, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6)
                            Image(systemName: "pencil").font(.pg(size: 15, weight: .bold)).opacity(0.5)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("루틴 이름 \(routine.name), 바꾸기")
                    .accessibilityIdentifier("routine.rename")
                    MetaLine(["\(routine.items.count)종목", "\(routine.items.reduce(0) { $0 + $1.sets })세트"])
                }
                Spacer()
                let levels = store.muscleLevels(for: routine)
                MuscleFigure(levels: levels, sides: MuscleFigure.mainSide(levels), height: 64)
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
                            .font(.pg(size: 17, weight: .bold))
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

/// The weekly plan in one card: one line saying what the plan does and a strip of seven days.
/// In 요일 고정 a day is tapped to pick its routine (or rest); in 연속 순환 the strip previews the
/// coming week. How the plan works (the mode, rest days, restart) lives in a sheet behind 방식,
/// since it is set once and rarely touched.
struct WeekPlanCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.surfaceStyle) private var surface
    let store: WorkoutStore
    private let names = ["일", "월", "화", "수", "목", "금", "토"]
    @State private var showingSettings = false

    var body: some View {
        VStack(alignment: .leading, spacing: PGMetric.gap) {
            HStack {
                Text("주간 플랜").font(PGFont.section)
                Spacer()
                Button { showingSettings = true } label: {
                    HStack(spacing: 4) {
                        Text(store.planMode == .weekday ? "요일 고정" : "연속 순환")
                        Image(systemName: "chevron.right").font(.pg(size: 10, weight: .bold))
                    }
                    .font(.pg(size: 12, weight: .bold)).opacity(0.7)
                    .frame(minHeight: 32).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("플랜 방식 \(store.planMode == .weekday ? "요일 고정" : "연속 순환"), 바꾸기")
                .accessibilityIdentifier("plan.settings")
            }
            Text(caption).font(.pg(size: 12)).lineLimit(1).minimumScaleFactor(0.85).muted()
            if store.planMode == .weekday { weekdayStrip } else { rotationStrip }
        }
        .pgCard()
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
            (store.routines.map { Self.short($0.name) } + [store.rotationRestDays == 0 ? "다시 처음" : "휴식 \(store.rotationRestDays)일"]).joined(separator: " → ")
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

    // MARK: 연속 순환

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

    var body: some View {
        VStack(alignment: .leading, spacing: PGMetric.gap) {
            HStack {
                Text("플랜 방식").font(PGFont.question)
                Spacer()
                Button("완료") { dismiss() }.font(.pg(size: 15, weight: .bold))
            }
            VStack(spacing: 0) {
                option(.weekday, "요일 고정", "월요일은 가슴, 수요일은 등처럼 요일마다 루틴을 정해요")
                Divider().overlay(.primary.opacity(0.12))
                option(.rotation, "연속 순환", "요일과 상관없이 운동한 날 기준으로 루틴을 순서대로 돌려요")
            }
            .pgCard(padding: 12)
            if store.planMode == .rotation {
                VStack(spacing: 0) {
                    PGRow("한 바퀴 뒤 휴식") {
                        HStack(spacing: 8) {
                            stepper("minus", label: "휴식 하루 줄이기") { store.setRotationRestDays(store.rotationRestDays - 1) }
                            Text("\(store.rotationRestDays)일").font(.pg(size: 15, weight: .black)).monospacedDigit().frame(minWidth: 30)
                            stepper("plus", label: "휴식 하루 늘리기") { store.setRotationRestDays(store.rotationRestDays + 1) }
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
            Spacer(minLength: 0)
        }
        .padding(PGMetric.screenPadding)
        .foregroundStyle(theme.text)
        .background(theme.bg.ignoresSafeArea())
        .presentationDetents([.medium])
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
