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
                        Text("불러오기에서 분할을 고르거나 새 루틴을 만드세요")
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
                Label("불러오기", systemImage: "square.and.arrow.down").font(.pg(size: 13, weight: .bold))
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
        HStack(spacing: 12) {
            MuscleFigure(levels: store.muscleLevels(for: routine), height: 40)
                .frame(width: 58, height: 44)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(routine.name).font(PGFont.title).lineLimit(1)
                    if routine.id == store.todayRoutine?.id { PGPill(title: "오늘") }
                }
                MetaLine(["\(routine.items.count)종목", "\(routine.items.reduce(0) { $0 + $1.sets })세트"])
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
                if let exercise { MuscleFigure(levels: exercise.thumbnailLevels, sides: exercise.figureSides, height: 38) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(exercise?.displayName ?? item.exerciseID).font(.pg(size: 15, weight: .bold)).lineLimit(1)
                    if let exercise { Text(exercise.muscleSummary).font(.pg(size: 11)).lineLimit(1).muted() }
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
            Image(systemName: symbol).font(.pg(size: 12, weight: .bold)).frame(width: 32, height: 32)
                .background(.primary.opacity(0.08), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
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

/// The weekly plan in one card: a 요일 고정 / 연속 순환 switch, one line saying what that mode does,
/// and a strip of seven days that shows the plan. In 요일 고정 a day is tapped to pick its routine
/// (or rest); in 연속 순환 the strip previews the coming week and one row sets the rest days.
struct WeekPlanCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.surfaceStyle) private var surface
    let store: WorkoutStore
    private let names = ["일", "월", "화", "수", "목", "금", "토"]

    var body: some View {
        VStack(alignment: .leading, spacing: PGMetric.gap) {
            HStack {
                Text("주간 플랜").font(PGFont.section)
                Spacer()
                modeSwitch
            }
            HStack(spacing: 8) {
                Text(caption).font(.pg(size: 12)).lineLimit(1).minimumScaleFactor(0.85).muted()
                Spacer(minLength: 4)
                if store.planMode == .rotation {
                    Button("처음부터") { store.restartRotation() }
                        .font(.pg(size: 12, weight: .bold)).opacity(0.7)
                        .accessibilityHint("오늘부터 첫 루틴으로 다시 시작해요")
                }
            }
            if store.planMode == .weekday { weekdayStrip } else { rotationStrip; restRow }
        }
        .pgCard()
    }

    /// What the selected mode does, in one line, plus the current state.
    private var caption: String {
        switch store.planMode {
        case .weekday:
            store.trainingDays.isEmpty ? "요일을 눌러 루틴을 정하세요. 정하기 전엔 루틴을 순서대로 보여줘요" : "주 \(store.trainingDays.count)일  요일을 눌러 루틴을 바꿔요"
        case .rotation:
            "운동한 날 기준으로 루틴을 순서대로 돌려요"
        }
    }

    private var modeSwitch: some View {
        HStack(spacing: 0) {
            ForEach([(PlanMode.weekday, "요일 고정"), (PlanMode.rotation, "연속 순환")], id: \.0) { mode, title in
                let on = store.planMode == mode
                Button { withAnimation(.snappy) { store.setPlanMode(mode) } } label: {
                    Text(title).font(.pg(size: 12, weight: .bold)).lineLimit(1).fixedSize()
                        .padding(.horizontal, 11).frame(height: 28)
                        .foregroundStyle(on ? theme.onAccent : .primary.opacity(0.6))
                        .background { if on { Capsule().fill(theme.accentColor) } }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("plan.\(mode == .weekday ? "weekday" : "rotation")")
            }
        }
        .padding(2)
        .background(.primary.opacity(0.1), in: Capsule())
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

    /// "가슴 → 등 → 하체 → 휴식" and how many rest days follow each round.
    private var restRow: some View {
        HStack(spacing: 8) {
            Text((store.routines.map { Self.short($0.name) } + [store.rotationRestDays == 0 ? "다시 처음" : "휴식"]).joined(separator: " → "))
                .font(.pg(size: 13, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 6)
            Text("휴식").font(.pg(size: 12, weight: .bold)).muted()
            stepper("minus", label: "휴식 하루 줄이기") { store.setRotationRestDays(store.rotationRestDays - 1) }
            Text("\(store.rotationRestDays)일").font(.pg(size: 14, weight: .black)).monospacedDigit().frame(minWidth: 28)
            stepper("plus", label: "휴식 하루 늘리기") { store.setRotationRestDays(store.rotationRestDays + 1) }
        }
        .padding(.top, 2)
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
    /// `undecided`: nothing is planned yet, so empty days read "–" rather than claiming a rest day.
    private func dayCell(_ label: String, routine: Routine?, isToday: Bool, undecided: Bool = false) -> some View {
        VStack(spacing: 3) {
            Text(label).font(.pg(size: 11, weight: .bold)).opacity(routine == nil ? 0.6 : 0.85)
            Text(routine.map { Self.short($0.name) } ?? (undecided ? "–" : "휴식"))
                .font(.pg(size: 12, weight: routine == nil ? .semibold : .black))
                .lineLimit(1).minimumScaleFactor(0.6)
                .opacity(routine == nil ? 0.45 : 1)
        }
        .frame(maxWidth: .infinity).frame(height: 54)
        .foregroundStyle(routine == nil ? AnyShapeStyle(.primary) : AnyShapeStyle(onFill))
        .background(routine == nil ? AnyShapeStyle(.primary.opacity(0.06)) : AnyShapeStyle(fill),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            if isToday { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.primary.opacity(0.8), lineWidth: 2) }
        }
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func stepper(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.pg(size: 12, weight: .bold)).frame(width: 30, height: 30)
                .background(.primary.opacity(0.1), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    /// A routine's name shortened for a day cell: "가슴과 삼두" → "가슴", "등과 이두" → "등", "하체" → "하체".
    static func short(_ name: String) -> String {
        guard var first = name.split(separator: " ").first.map(String.init) else { return name }
        if first.count > 1, let last = first.last, last == "과" || last == "와" { first.removeLast() }
        return first
    }
}
