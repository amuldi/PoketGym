import SwiftUI

/// One routine as a timeline: plain numbers on a thin rail, one card per exercise.
/// Tap a card to change its sets and reps, press and hold a card and drag it to change the order,
/// swipe a card left to take it out. The list is a system `List`, so scrolling, reordering and
/// swiping are handled by UIKit and never fight each other.
/// The name is edited in place, the red trash deletes the routine at once (the routine list offers
/// an undo), and the start button sits at the bottom where the tab bar would be.
struct RoutineDetailView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(AppNavigator.self) private var navigator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let routine: Routine
    let store: WorkoutStore

    @State private var renaming = false
    @State private var draftName = ""
    @State private var nameProblem: String?
    @FocusState private var nameFocused: Bool
    @State private var editing: RoutineItem?
    @State private var showingPicker = false
    @State private var toast: ToastMessage?
    /// Visible height of the list (between the navigation bar and the start button) and of its header,
    /// so the exercise rows can share what is left and no empty band stays at the bottom.
    @State private var listHeight: CGFloat = 0
    @State private var headerHeight: CGFloat = 0

    /// The stored version, so edits show right away.
    private var current: Routine { store.routines.first { $0.id == routine.id } ?? routine }
    private var items: [RoutineItem] { current.items }

    var body: some View {
        List {
            header
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
                .timelineRow(top: 4, bottom: 14)
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                exerciseRow(index, item)
                    .frame(height: rowHeight)
                    .timelineRow()
                    .swipeActions(edge: .trailing, allowsFullSwipe: items.count > 1) { removeAction(item) }
            }
            .onMove(perform: move)
            addRow
                .frame(height: rowHeight * 0.6)
                .timelineRow()
                .moveDisabled(true)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 0)
        // The size is already the area between the navigation bar and the start button.
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { listHeight = $0 }
        .background(theme.bg.ignoresSafeArea())
        .foregroundStyle(theme.text)
        .safeAreaInset(edge: .bottom, spacing: 0) { dock }
        .sensoryFeedback(.selection, trigger: items.map(\.id))
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: deleteRoutine) {
                    Image(systemName: "trash").foregroundStyle(.red)
                }
                .accessibilityLabel("루틴 삭제")
                .accessibilityIdentifier("routine.delete")
            }
        }
        .onAppear { withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { navigator.hidesTabBar = true } }
        .onDisappear { withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { navigator.hidesTabBar = false } }
        .task(id: toast?.id) {
            guard toast != nil else { return }
            try? await Task.sleep(for: .seconds(4))
            withAnimation { toast = nil }
        }
        .sheet(item: $editing) { item in
            SetsRepsSheet(title: name(of: item), sets: item.sets, reps: item.reps) { sets, reps in
                update(item) { $0.sets = sets; $0.reps = reps }
            }
            .environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
        .sheet(isPresented: $showingPicker) {
            ExercisePickerView(exercises: store.exercises, excludedIDs: Set(current.exerciseIDs), store: store) { exercise in
                save(current.items + [RoutineItem(exerciseID: exercise.id)])
            }
            .environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
    }

    // MARK: Layout

    /// Rows share the visible height (the add row counts as 0.6 of a row): 72–128 pt.
    private var rowHeight: CGFloat {
        let space = listHeight - headerHeight - 18
        guard space > 0 else { return 96 }
        return min(max(space / (CGFloat(items.count) + 0.6), 72), 128)
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            if renaming {
                TextField("루틴 이름", text: $draftName)
                    .font(.pg(size: 30, weight: .bold))
                    .focused($nameFocused)
                    .submitLabel(.done)
                    .onSubmit { commitName() }
                    .onChange(of: draftName) { nameProblem = nil }
                    .padding(.bottom, 2)
                    .overlay(alignment: .bottom) { Rectangle().fill(theme.text).frame(height: 2) }
                    .accessibilityIdentifier("routine.nameField")
            } else {
                Button(action: beginRename) {
                    HStack(spacing: 8) {
                        Text(current.name).font(.pg(size: 30, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6)
                        Image(systemName: "pencil").font(.pg(size: 18, weight: .bold)).muted()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("루틴 이름 \(current.name), 바꾸기")
                .accessibilityIdentifier("routine.rename")
            }
            if let nameProblem {
                Text(nameProblem).font(.pg(size: 13)).foregroundStyle(.red)
            }
            HStack(spacing: 12) {
                Text("\(items.count)종목")
                Text("\(items.reduce(0) { $0 + $1.sets })세트")
                Text("\(items.reduce(0) { $0 + $1.sets * $1.reps })회")
            }
            .font(.pg(size: 15)).monospacedDigit().muted()
            .accessibilityElement(children: .combine)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: nameFocused) { _, focused in
            if !focused, renaming { commitName(leaving: true) }
        }
    }

    // MARK: Rows

    private enum RowState { case idle, done, now }

    /// Progress of the workout running from this routine: finished exercises and the one to do now.
    private func state(of item: RoutineItem) -> RowState {
        guard let workout = store.activeWorkout, workout.routineName == current.name else { return .idle }
        func worked(_ i: RoutineItem) -> Int { workout.sets(for: i.exerciseID).filter { !$0.isWarmup }.count }
        if worked(item) >= item.sets { return .done }
        return items.first { worked($0) < $0.sets }?.id == item.id ? .now : .idle
    }

    private func exerciseRow(_ index: Int, _ item: RoutineItem) -> some View {
        let exercise = store.exercise(id: item.exerciseID)
        let state = state(of: item)
        let figure = min(max(rowHeight - 36, 44), 84)
        return HStack(spacing: 10) {
            rail(top: index > 0, bottom: true) {
                Group {
                    if state == .done {
                        Image(systemName: "checkmark").font(.pg(size: 14, weight: .heavy))
                    } else {
                        Text("\(index + 1)").font(PGFont.display(17)).monospacedDigit()
                    }
                }
                .foregroundStyle(theme.text.opacity(state == .now ? 1 : 0.5))
            }
            Button { editing = item } label: {
                HStack(spacing: 12) {
                    if let exercise {
                        MuscleFigure(levels: exercise.thumbnailLevels, sides: [.front, .back], height: figure)
                            .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(exercise?.displayName ?? item.exerciseID)
                            .font(.pg(size: 16, weight: .bold)).lineLimit(2).multilineTextAlignment(.leading)
                        HStack(spacing: 6) {
                            if state == .now {
                                Text("지금").font(.pg(size: 11, weight: .bold))
                                    .padding(.horizontal, 7).padding(.vertical, 1)
                                    .foregroundStyle(theme.onAccent).background(theme.accentColor, in: Capsule())
                            }
                            if let exercise { Text(exercise.muscleSummary).font(.pg(size: 12.5)).lineLimit(1).muted() }
                        }
                    }
                    Spacer(minLength: 4)
                    // Sets × reps, numbers only.
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(item.sets)").font(PGFont.display(21))
                        Text("×").font(.pg(size: 15, weight: .semibold)).muted()
                        Text("\(item.reps)").font(PGFont.display(21))
                    }
                    .monospacedDigit().lineLimit(1).fixedSize()
                }
                .padding(.leading, 10).padding(.trailing, 16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .background(theme.text.opacity(0.07), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay {
                    if state == .now {
                        RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(theme.text, lineWidth: 1.5)
                    }
                }
                .opacity(state == .done ? 0.45 : 1)
                .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.vertical, 5)
            .accessibilityLabel("\(index + 1)번째 \(exercise?.displayName ?? item.exerciseID), \(item.sets)세트 \(item.reps)회")
            .accessibilityHint("눌러서 세트와 횟수를 바꿔요. 길게 눌러 끌면 순서가 바뀌어요")
            .accessibilityAction(named: "위로 이동") { move(index, by: -1) }
            .accessibilityAction(named: "아래로 이동") { move(index, by: 1) }
            .accessibilityIdentifier("routine.item.\(item.exerciseID)")
        }
        .contentShape(.dragPreview, RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    /// "+ 종목 추가" at the end of the rail.
    private var addRow: some View {
        Button { showingPicker = true } label: {
            HStack(spacing: 10) {
                rail(top: true, bottom: false) { Image(systemName: "plus").font(.pg(size: 18, weight: .medium)) }
                Text("종목 추가").font(.pg(size: 16, weight: .bold))
                Spacer(minLength: 0)
            }
            .foregroundStyle(theme.text.opacity(0.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("routine.addExercise")
    }

    /// The number column: a thin vertical line through the row, broken where the mark sits.
    private func rail<Mark: View>(top: Bool, bottom: Bool, @ViewBuilder mark: () -> Mark) -> some View {
        ZStack {
            VStack(spacing: 0) {
                Rectangle().fill(top ? theme.text.opacity(0.14) : .clear).frame(width: 1.5)
                Rectangle().fill(bottom ? theme.text.opacity(0.14) : .clear).frame(width: 1.5)
            }
            mark().frame(width: 24, height: 30).background(theme.bg)
        }
        .frame(width: 24)
        .frame(maxHeight: .infinity)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func removeAction(_ item: RoutineItem) -> some View {
        if items.count > 1 {
            Button(role: .destructive) { remove(item) } label: { Label("빼기", systemImage: "trash") }
                .tint(.red)
        } else {
            Button { show("종목이 하나는 있어야 해요. 루틴을 지우려면 오른쪽 위 휴지통을 눌러요") } label: {
                Label("빼기", systemImage: "trash")
            }
            .tint(.gray)
        }
    }

    // MARK: Bottom

    private var dock: some View {
        Group {
            if let workout = store.activeWorkout {
                Button { navigator.wantsStart = true } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("운동 중").font(.pg(size: 11.5, weight: .semibold)).opacity(0.6)
                            Text(workout.routineName ?? "자유 운동").font(.pg(size: 15, weight: .bold)).lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        WorkoutClock(workout: workout, size: 22)
                        Text("이어하기").font(.pg(size: 13, weight: .bold))
                            .padding(.horizontal, 13).frame(height: 32)
                            .background(theme.onAccent.opacity(0.12), in: Capsule())
                    }
                    .padding(.leading, 18).padding(.trailing, 12)
                    .frame(height: 64)
                    .foregroundStyle(theme.onAccent)
                    .background(theme.accentColor, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("운동 중, 이어하기")
                .accessibilityIdentifier("routine.continue")
            } else {
                Button(action: start) { Label("운동 시작", systemImage: "play.fill") }
                    .buttonStyle(PGButtonStyle(height: 56))
                    .accessibilityIdentifier("routine.start")
            }
        }
        // The toast floats above the button without changing the list's height.
        .overlay(alignment: .top) {
            if let toast {
                UndoToast(text: toast.text, onUndo: undoAction(for: toast))
                    .alignmentGuide(.top) { $0[.bottom] + 10 }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.snappy(duration: 0.25), value: toast?.id)
        .padding(.horizontal, PGMetric.screenPadding)
        .padding(.top, 14).padding(.bottom, 6)
        .background(LinearGradient(colors: [theme.bg.opacity(0), theme.bg], startPoint: .top, endPoint: .init(x: 0.5, y: 0.35)))
    }

    // MARK: Actions

    private func name(of item: RoutineItem) -> String { store.exercise(id: item.exerciseID)?.displayName ?? item.exerciseID }

    private func save(_ next: [RoutineItem]) {
        do { try store.updateRoutine(id: routine.id, items: next) } catch { show("저장하지 못했어요. 다시 시도해 주세요") }
    }

    private func update(_ item: RoutineItem, _ change: (inout RoutineItem) -> Void) {
        var next = current.items
        guard let index = next.firstIndex(where: { $0.id == item.id }) else { return }
        change(&next[index])
        save(next)
    }

    private func move(from source: IndexSet, to destination: Int) {
        var next = current.items
        next.move(fromOffsets: source, toOffset: destination)
        save(next)
    }

    private func move(_ index: Int, by delta: Int) {
        var next = current.items
        let target = index + delta
        guard next.indices.contains(index), next.indices.contains(target) else { return }
        next.swapAt(index, target)
        save(next)
    }

    private func remove(_ item: RoutineItem) {
        var next = current.items
        guard next.count > 1, let index = next.firstIndex(where: { $0.id == item.id }) else { return }
        next.remove(at: index)
        save(next)
        show("\(name(of: item))을(를) 뺐어요") {
            var back = current.items
            guard !back.contains(where: { $0.id == item.id }) else { return }
            back.insert(item, at: min(index, back.count))
            save(back)
        }
    }

    private func undoAction(for message: ToastMessage) -> (() -> Void)? {
        guard let undo = message.undo else { return nil }
        return { undo(); withAnimation { toast = nil } }
    }

    private func show(_ text: String, undo: (() -> Void)? = nil) {
        withAnimation { toast = ToastMessage(text: text, undo: undo) }
    }

    private func beginRename() {
        draftName = current.name
        nameProblem = nil
        renaming = true
        nameFocused = true
    }

    private func nameIssue(_ name: String) -> String? {
        if name.isEmpty { return "이름을 입력해 주세요" }
        if store.routines.contains(where: { $0.id != routine.id && $0.name == name }) { return "이미 '\(name)' 루틴이 있어요" }
        return nil
    }

    /// Return keeps the field open on a problem; leaving the field keeps the old name instead.
    private func commitName(leaving: Bool = false) {
        guard renaming else { return }
        let name = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
        if let issue = nameIssue(name) {
            if leaving {
                renaming = false
                nameProblem = nil
                show("\(issue). 이전 이름으로 둘게요")
            } else {
                nameProblem = issue
                nameFocused = true
            }
            return
        }
        if name != current.name {
            do { try store.updateRoutine(id: routine.id, name: name, items: nil) } catch { show("이름을 바꾸지 못했어요") }
        }
        renaming = false
        nameProblem = nil
    }

    private func start() {
        do { try store.startWorkout(from: current) } catch { show("운동을 시작할 수 없어요") }
    }

    /// Deletes at once and goes back; the routine list shows the undo.
    private func deleteRoutine() {
        navigator.deletedRoutine = store.deleteRoutineForUndo(id: routine.id)
        dismiss()
    }
}

private struct ToastMessage: Identifiable {
    let id = UUID()
    let text: String
    var undo: (() -> Void)?
}

/// A short dark message with an optional "되돌리기".
struct UndoToast: View {
    @Environment(\.theme) private var theme
    let text: String
    var onUndo: (() -> Void)?

    var body: some View {
        HStack(spacing: 10) {
            Text(text).font(.pg(size: 14)).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
            if let onUndo {
                Button("되돌리기", action: onUndo)
                    .font(.pg(size: 14, weight: .bold)).underline()
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("toast.undo")
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .foregroundStyle(theme.text)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
        .padding(.horizontal, PGMetric.screenPadding)
        .accessibilityElement(children: .contain)
    }
}

/// Sets and reps on two wheels, with a few common pairs one tap away.
private struct SetsRepsSheet: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let title: String
    @State private var sets: Int
    @State private var reps: Int
    let onDone: (Int, Int) -> Void
    private let presets = [(3, 8), (3, 10), (3, 12), (4, 8), (5, 5)]

    init(title: String, sets: Int, reps: Int, onDone: @escaping (Int, Int) -> Void) {
        self.title = title
        _sets = State(initialValue: sets)
        _reps = State(initialValue: reps)
        self.onDone = onDone
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(.pg(size: 18, weight: .bold)).lineLimit(1)
            HStack(spacing: 8) {
                wheel("세트", value: $sets, range: 1...10)
                wheel("회", value: $reps, range: 1...50)
            }
            .frame(height: 160)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(presets.indices, id: \.self) { i in
                        let pair = presets[i]
                        Button("\(pair.0) × \(pair.1)") { withAnimation { sets = pair.0; reps = pair.1 } }
                            .font(.pg(size: 14, weight: .bold)).monospacedDigit()
                            .padding(.horizontal, 13).frame(height: 34)
                            .overlay(Capsule().strokeBorder(theme.text.opacity(0.15)))
                            .buttonStyle(.plain)
                    }
                }
            }
            HStack(spacing: 8) {
                Button("취소") { dismiss() }.buttonStyle(PGButtonStyle(kind: .secondary, height: 50))
                Button("완료") { onDone(sets, reps); dismiss() }
                    .buttonStyle(PGButtonStyle(height: 50))
                    .accessibilityIdentifier("setsReps.done")
            }
        }
        .foregroundStyle(theme.text)
        .padding(.horizontal, 20).padding(.top, 24).padding(.bottom, 8)
        .presentationDetents([.height(400)])
        .presentationDragIndicator(.visible)
    }

    private func wheel(_ unit: String, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        Picker(unit, selection: value) {
            ForEach(Array(range), id: \.self) { Text("\($0) \(unit)").tag($0) }
        }
        .pickerStyle(.wheel)
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("setsReps.\(unit)")
    }
}

private extension View {
    /// A List row without separators, background or default insets.
    func timelineRow(top: CGFloat = 0, bottom: CGFloat = 0) -> some View {
        listRowInsets(EdgeInsets(top: top, leading: PGMetric.screenPadding, bottom: bottom, trailing: PGMetric.screenPadding))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}
