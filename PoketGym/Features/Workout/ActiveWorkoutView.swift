import SwiftUI

/// Logging screen for the running workout, built to be read at a glance between sets:
/// - time, volume and sets in big numbers across the top,
/// - how close the session is to a heavier sticker, as the logo silhouette filling up,
/// - the chosen exercise opened as a card whose rows are checked off one by one; tapping a row's
///   weight or reps opens the ruler sheet. The other exercises sit folded underneath,
/// - a floating dock at the bottom shaped like the tab bar: one large "세트 완료" button and the rest
///   length, which turns into a rest countdown after every set.
struct ActiveWorkoutView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.surfaceStyle) private var surface
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let store: WorkoutStore

    @State private var showingPicker = false
    @State private var removing: String?
    @State private var editing: EditTarget?
    @State private var confirmingFinish = false
    /// Exercise whose trend is open from the card menu.
    @State private var historyID: String?
    /// Value a tile had when a vertical swipe on it began.
    @State private var swipeStart: Double?
    @AppStorage("restSeconds") private var restSeconds = 90
    /// Exercise whose pinned note is being edited, and the text.
    @State private var noteExerciseID: String?
    @State private var noteDraft = ""
    @State private var notesVersion = 0

    typealias SetDraft = WorkoutDraft.Row
    typealias RestTimer = WorkoutDraft.Rest

    // The state between sets lives in the store's draft, so it survives collapsing this screen
    // (which rebuilds it) and the app being closed.
    private var draft: WorkoutDraft { store.draft }
    /// Sets planned but not yet done, per exercise.
    private var plans: [String: [SetDraft]] { get { draft.plans } nonmutating set { draft.plans = newValue } }
    /// The exercise on screen.
    private var selected: String? { get { draft.selected } nonmutating set { draft.selected = newValue } }
    /// Which planned row the dock logs, per exercise.
    private var current: [String: Int] { get { draft.current } nonmutating set { draft.current = newValue } }
    private var rest: RestTimer? { get { draft.rest } nonmutating set { draft.rest = newValue } }
    /// The working set just logged, waiting for an optional RPE during the rest.
    private var rpeSetID: UUID? { get { draft.rpeSetID } nonmutating set { draft.rpeSetID = newValue } }

    private func isCardio(_ id: String) -> Bool { store.exercise(id: id)?.isCardio == true }

    struct HistoryTarget: Identifiable { let id: String }

    /// The planned row whose weight and reps the input sheet edits.
    struct EditTarget: Identifiable, Hashable {
        let exerciseID: String
        let offset: Int
        var id: String { "\(exerciseID).\(offset)" }
    }

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            if let workout = store.activeWorkout {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        stats(workout)
                        if workout.exerciseIDs.isEmpty {
                            emptyState
                        } else {
                            // The routine's own order. Only the exercise being done is open; finished and
                            // coming ones fold to one line, so the whole session fits on one screen.
                            VStack(spacing: PGMetric.gap) {
                                let focused = focusedID(workout)
                                ForEach(workout.exerciseIDs, id: \.self) { id in
                                    Group {
                                        if id == focused { card(id, workout: workout) } else { folded(id, workout: workout) }
                                    }
                                    .id(id)
                                }
                                addExerciseButton
                            }
                        }
                    }
                    .padding(.horizontal, PGMetric.screenPadding)
                    .padding(.top, 4).padding(.bottom, 24)
                    .foregroundStyle(theme.text)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
                .safeAreaInset(edge: .bottom, spacing: 0) { dock(workout) }
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) { header }
        // The Lock Screen / Dynamic Island activity and the end-of-rest notification follow the workout.
        .onChange(of: activitySignature) { _, _ in syncActivity() }
        .onAppear { syncActivity() }
        .onChange(of: store.activeWorkout == nil) { _, ended in if ended { RestAlerts.clear() } }
        .sheet(item: $editing) { target in inputSheet(target) }
        .sheet(item: Binding(get: { historyID.map(HistoryTarget.init) }, set: { historyID = $0?.id })) { target in
            NavigationStack {
                if let exercise = store.exercise(id: target.id) { ExerciseDetailView(exercise: exercise, store: store) }
            }
            .environment(\.theme, theme)
            .preferredColorScheme(theme.colorScheme)
            .presentationDetents([.large])
        }
        #if DEBUG
        // Design review: PG_REST=84 opens with that many seconds of rest left.
        .task {
            if let left = ProcessInfo.processInfo.environment["PG_REST"].flatMap(Double.init) {
                rest = RestTimer(end: .now.addingTimeInterval(left), length: Double(restSeconds))
            }
        }
        #endif
        .sheet(isPresented: $showingPicker) {
            ExercisePickerView(exercises: store.exercises, excludedIDs: Set(store.activeWorkout?.exerciseIDs ?? []), store: store) { exercise in
                try? store.addExercise(exercise.id)
                selected = exercise.id
            }
        }
        .alert("종목 메모", isPresented: Binding(get: { noteExerciseID != nil }, set: { if !$0 { noteExerciseID = nil } })) {
            TextField("예: 벤치 3번 칸, 그립 81cm", text: $noteDraft)
            Button("취소", role: .cancel) { noteExerciseID = nil }
            Button("저장") {
                if let id = noteExerciseID { ExerciseNotes.set(noteDraft, for: id); notesVersion += 1 }
                noteExerciseID = nil
            }
        } message: {
            Text("기구 세팅값처럼 매번 보는 내용을 고정해 두면 이 종목을 할 때마다 보여요")
        }
        .confirmationDialog("이 종목을 뺄까요?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                            titleVisibility: .visible) {
            Button("종목 빼기", role: .destructive) {
                if let id = removing {
                    store.removeExercise(id)
                    plans[id] = nil
                    if selected == id { selected = nil }
                }
                removing = nil
            }
            Button("취소", role: .cancel) { removing = nil }
        }
        .confirmationDialog(setCount == 0 ? "기록 없이 닫을까요?" : "운동을 마칠까요?", isPresented: $confirmingFinish, titleVisibility: .visible) {
            if setCount == 0 {
                Button("기록 없이 닫기", role: .destructive) { finish() }
            } else {
                Button("마치고 저장") { finish() }
            }
            Button("계속하기", role: .cancel) {}
        } message: {
            Text(setCount == 0 ? "아직 기록한 세트가 없어서 저장할 게 없어요" : "\(setCount)세트를 저장하고 결과를 보여 드려요")
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 8) {
            Button { dismiss() } label: { Image(systemName: "chevron.down").font(.pg(size: 18, weight: .bold)) }
                .frame(width: 44, height: 44)
                .accessibilityLabel("접기")
                .accessibilityIdentifier("workout.collapse")
            VStack(alignment: .leading, spacing: 1) {
                // The screen itself says a workout is running; only a pause needs saying.
                if store.activeWorkout?.pausedAt != nil {
                    Text("일시정지됨").font(.pg(size: 11, weight: .bold)).muted()
                }
                Text(store.activeWorkout?.routineName ?? "자유 운동").font(PGFont.title).lineLimit(1)
            }
            Spacer(minLength: 8)
            if let workout = store.activeWorkout {
                let paused = workout.pausedAt != nil
                Button { paused ? store.resumeWorkout() : store.pauseWorkout() } label: {
                    PGIconButtonLabel(systemName: paused ? "play.fill" : "pause.fill")
                }
                .buttonStyle(.plain)
                .accessibilityLabel(paused ? "다시 시작" : "일시정지")
                .accessibilityIdentifier(paused ? "workout.resume" : "workout.pause")
            }
            // The flag sits where a thumb lands between sets, so it asks first.
            Button { confirmingFinish = true } label: {
                PGIconButtonLabel(systemName: "flag.fill", filled: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("운동 마치기")
            .accessibilityIdentifier("workout.finish")
        }
        .padding(.leading, 8).padding(.trailing, PGMetric.screenPadding).padding(.vertical, 4)
        .foregroundStyle(theme.text)
        .background(theme.bg)
    }

    /// Saves straight away; a workout with no sets is dropped.
    private func finish() {
        if setCount == 0 {
            store.cancelWorkout()
            dismiss()
        } else {
            _ = try? store.finishWorkout()
        }
    }

    private var setCount: Int { store.activeWorkout?.sets.count ?? 0 }

    // MARK: Stats

    private func stats(_ workout: ActiveWorkout) -> some View {
        let planned = workout.exerciseIDs.reduce(0) { $0 + plan(for: $1).count }
        let volume = workout.sets.reduce(0) { $0 + $1.volume }
        return HStack(alignment: .top, spacing: 0) {
            stat("시간") { WorkoutClock(workout: workout, size: 28).foregroundStyle(theme.bgBar) }
            stat("볼륨") {
                PGNumber(value: volume.weightNumber, unit: WeightUnit.current.symbol, size: 28)
            }
            stat("세트") {
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text("\(setCount)").font(PGFont.display(28))
                    Text("/\(setCount + planned)").font(PGFont.display(16)).muted()
                }
                .monospacedDigit().lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func stat(_ title: String, @ViewBuilder value: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.pg(size: 11, weight: .bold)).muted()
            value()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            PGIconView(icon: .dumbbell, size: 52).opacity(0.5)
            Text("종목을 추가하면 시작해요").font(PGFont.bodyBold)
            Text("첫 세트를 완료하면 시간이 흐르기 시작해요").font(.pg(size: 12)).muted()
            Button { showingPicker = true } label: { PGIconLabel(title: "종목 추가", icon: .plus) }
                .buttonStyle(PGButtonStyle(height: 50))
                .accessibilityIdentifier("workout.addExercise")
                .padding(.top, 6)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 40)
    }

    private var addExerciseButton: some View {
        Button { showingPicker = true } label: {
            PGIconLabel(title: "종목 추가", icon: .plus).font(PGFont.bodyBold)
                .frame(maxWidth: .infinity).frame(height: 56)
                .background(RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous)
                    .strokeBorder(.primary.opacity(0.25), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
        .accessibilityIdentifier("workout.addExercise")
    }

    // MARK: Exercises

    private func focusedID(_ workout: ActiveWorkout) -> String? {
        if let selected, workout.exerciseIDs.contains(selected) { return selected }
        return workout.exerciseIDs.first { !plan(for: $0).isEmpty } ?? workout.exerciseIDs.first
    }

    /// An exercise that is not on screen: one line with its muscles and progress; tap to open it.
    private func folded(_ id: String, workout: ActiveWorkout) -> some View {
        let exercise = store.exercise(id: id)
        let done = workout.sets(for: id).count
        let pending = plan(for: id)
        let total = done + pending.count
        let finished = total > 0 && pending.isEmpty
        return Button { WorkoutSound.play(.open); selected = id } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(exercise?.displayName ?? id).font(PGFont.bodyBold).lineLimit(1)
                    HStack(spacing: 6) {
                        if let partner = draft.supersets[id] {
                            Label("슈퍼세트 · \(store.exercise(id: partner)?.displayName ?? partner)", systemImage: "link")
                                .font(.pg(size: 11, weight: .bold)).lineLimit(1)
                        } else {
                            Text(finished ? "완료" : pending.first.map { "다음  \(draftText($0))" } ?? "세트 없음")
                                .font(.pg(size: 12)).lineLimit(1).muted()
                        }
                    }
                }
                Spacer(minLength: 8)
                ProgressMark(done: done, total: total)
            }
            // The whole row opens the exercise, not just the text and the progress mark.
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pgCard(padding: 12)
        .accessibilityLabel("\(exercise?.displayName ?? id), \(done)/\(total)세트")
        .accessibilityIdentifier("workout.tab.\(id)")
    }

    /// The exercise on screen: header, the set table and "세트 추가".
    private func card(_ id: String, workout: ActiveWorkout) -> some View {
        let exercise = store.exercise(id: id)
        let done = workout.sets(for: id)
        let pending = plan(for: id)
        let previous = previousSets(for: id)
        let prIndex = recordSetIndex(id, sets: done)
        let currentIndex = min(current[id] ?? 0, max(pending.count - 1, 0))
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(exercise?.displayName ?? id).font(.pg(size: 20, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6)
                    CheerLine(text: cheer(done: done, pending: pending, previous: previous, hasRecord: prIndex != nil))
                    if let partner = draft.supersets[id] {
                        Label("\(store.exercise(id: partner)?.displayName ?? partner)와 슈퍼세트", systemImage: "link")
                            .font(.pg(size: 12, weight: .bold)).lineLimit(1).muted()
                            .accessibilityIdentifier("workout.supersetBadge")
                    }
                }
                Spacer(minLength: 4)
                Menu {
                    if !pending.isEmpty {
                        Button { completeExercise(id) } label: { Label("남은 세트 모두 완료", systemImage: "checkmark.circle") }
                            .accessibilityIdentifier("workout.completeExercise")
                        Button { removeLastRow(id) } label: { Label("마지막 세트 빼기", systemImage: "minus.circle") }
                            .accessibilityIdentifier("workout.removeSet")
                    }
                    Menu {
                        ForEach([30, 60, 90, 120, 180], id: \.self) { seconds in
                            Button { restSeconds = seconds } label: {
                                if restSeconds == seconds { Label("\(seconds)초", systemImage: "checkmark") } else { Text("\(seconds)초") }
                            }
                        }
                    } label: { Label("휴식 시간 \(restSeconds)초", systemImage: "timer") }
                    .accessibilityIdentifier("workout.restLength")
                    Button { noteDraft = ExerciseNotes.note(for: id) ?? ""; noteExerciseID = id } label: {
                        Label(ExerciseNotes.note(for: id) == nil ? "메모 고정" : "메모 고치기", systemImage: "pin")
                    }
                    .accessibilityIdentifier("workout.note")
                    supersetMenu(id, workout: workout)
                    Button { historyID = id } label: { Label("기록 추이 보기", systemImage: "chart.xyaxis.line") }
                        .accessibilityIdentifier("workout.history")
                    Button(role: .destructive) { removing = id } label: { Label("종목 빼기", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis").font(.pg(size: 17, weight: .bold))
                        .frame(width: 40, height: 40).contentShape(Rectangle())
                }
                .accessibilityLabel("종목 메뉴")
                .accessibilityIdentifier("workout.exerciseMenu")
            }
            if let note = ExerciseNotes.note(for: id) {
                Button { noteDraft = note; noteExerciseID = id } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "pin.fill").font(.pg(size: 11, weight: .bold)).foregroundStyle(progress)
                        Text(note).font(.pg(size: 13, weight: .semibold)).lineLimit(2).multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 8)
                    .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                .id(notesVersion)
                .accessibilityLabel("고정 메모 \(note)")
                .accessibilityHint("눌러서 고치기")
            }
            if done.isEmpty, !pending.isEmpty, let advice = suggestion(for: id) {
                adviceRow(advice, exerciseID: id, pending: pending)
                    .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
            }
            HStack(spacing: Row.gap) {
                Text("세트").lineLimit(1).minimumScaleFactor(0.6).frame(width: Row.number, alignment: .leading)
                Text("지난번").frame(maxWidth: .infinity, alignment: .leading)
                Text(isCardio(id) ? "분" : WeightUnit.current.symbol).frame(width: Row.weight)
                Text(isCardio(id) ? "km" : "회").frame(width: Row.reps)
                Color.clear.frame(width: Row.check, height: 1)
            }
            .font(.pg(size: 11, weight: .bold)).lineLimit(1).muted()
            .padding(.top, 4)
            ForEach(Array(done.enumerated()), id: \.element.id) { index, set in
                doneRow(number: index, previous: previous, set: set, isRecord: index == prIndex)
            }
            ForEach(Array(pending.enumerated()), id: \.offset) { offset, _ in
                pendingRow(id, offset: offset, number: done.count + offset, previous: previous, isCurrent: offset == currentIndex)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("workout.row.\(id).\(offset)")
            }
            HStack(spacing: 8) {
                Button { addRow(id) } label: {
                    PGIconLabel(title: "세트 추가", icon: .plus, size: 14).font(.pg(size: 14, weight: .bold))
                        .foregroundStyle(progress)
                        .frame(maxWidth: .infinity).frame(height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("workout.addSet")
                // Everything left of this exercise logged in one go, e.g. when the sets were done as planned.
                if !pending.isEmpty, !isCardio(id) {
                    Button { completeExercise(id) } label: {
                        Label("종목 전체 완료", systemImage: "checkmark.circle").font(.pg(size: 14, weight: .bold))
                            .lineLimit(1).minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity).frame(height: 44)
                            .background(.primary.opacity(0.1), in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("남은 \(pending.count)세트를 계획한 값으로 한 번에 기록해요")
                    .accessibilityIdentifier("workout.completeExerciseButton")
                }
            }
        }
        .pgCard(padding: 16)
        // The advice line eases in and out as the first set is logged or undone, instead of popping.
        .animation(reduceMotion ? nil : .smooth(duration: 0.35), value: done.isEmpty)
    }

    /// Progress and check color inside the exercise cards, picked against whatever the cards sit on.
    private var progress: Color { surface == .flat ? theme.bgBar : theme.cardBar }

    private func cheer(done: [WorkoutSet], pending: [SetDraft], previous: [WorkoutSet], hasRecord: Bool) -> String {
        if done.contains(where: \.isCardio) || pending.contains(where: { $0.minutes != nil }) {
            return pending.isEmpty ? "기록 완료" : "시간과 거리를 적고 체크하세요"
        }
        if hasRecord {
            guard let best = previous.max(by: { $0.weight < $1.weight }) else { return "새 기록이에요" }
            return "새 기록, 지난번 최고 \(best.weight.kgText)"
        }
        if pending.isEmpty { return done.isEmpty ? "세트를 추가해 주세요" : "모든 세트 완료" }
        if done.isEmpty {
            guard let best = previous.max(by: { $0.weight < $1.weight }) else { return "첫 기록을 남겨 볼까요" }
            return "지난번 최고 \(best.weight.kgText)"
        }
        return pending.count == 1 ? "마지막 세트예요" : "\(pending.count)세트 남았어요"
    }

    // MARK: Set rows

    /// Column widths shared by the header and every row.
    private enum Row {
        static let gap: CGFloat = 8
        static let number: CGFloat = 24
        static let weight: CGFloat = 76
        static let reps: CGFloat = 58
        static let check: CGFloat = 44
        static let height: CGFloat = 48
    }

    private func doneRow(number: Int, previous: [WorkoutSet], set: WorkoutSet, isRecord: Bool) -> some View {
        HStack(spacing: Row.gap) {
            setNumber(number, warmup: set.isWarmup, drop: set.isDrop).frame(width: Row.number, alignment: .leading).muted()
            VStack(alignment: .leading, spacing: 1) {
                previousLabel(previous, number)
                if let rpe = set.rpe {
                    Text("RPE \(rpe.formatted(.number.precision(.fractionLength(0...1))))").font(.pg(size: 11, weight: .bold)).monospacedDigit()
                }
            }
            if set.isCardio {
                valueTile(Text(Self.minutesText(set.durationSeconds.map { $0 / 60 })), done: true).frame(width: Row.weight)
                valueTile(Text(Self.kmText(set.distanceKm)), done: true).frame(width: Row.reps)
            } else {
                valueTile(Text(set.weight.weightNumber), done: true).frame(width: Row.weight)
                valueTile(Text("\(set.reps)"), done: true).frame(width: Row.reps)
            }
            Button { editSet(set) } label: {
                CheckCircle(state: .done)
                    // The record belongs to the set that broke it, so the badge sits on its check.
                    .overlay(alignment: .topTrailing) { if isRecord { PRBadge().offset(x: 6, y: -4) } }
            }
            .sensoryFeedback(.success, trigger: isRecord) { _, new in new }
                .buttonStyle(.plain)
                .accessibilityLabel("세트 \(number + 1) 완료 취소")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(set.isCardio ? "기록 \(number + 1), \(Self.minutesText(set.durationSeconds.map { $0 / 60 }))분 \(Self.kmText(set.distanceKm))킬로미터, 완료"
                            : "세트 \(number + 1), \(set.weight.weightNumber)\(WeightUnit.current.spoken) \(set.reps)회\(set.isDrop ? " 드롭" : ""), 완료")
    }

    private func pendingRow(_ id: String, offset: Int, number: Int, previous: [WorkoutSet], isCurrent: Bool) -> some View {
        HStack(spacing: Row.gap) {
            let draft = plan(for: id)[safe: offset]
            // Tapping the number cycles the kind the way the set column works on paper: 1 -> W (warm-up) -> D (drop) -> 1.
            Button { setDraft(id, offset, carry: false) { Self.cycleKind(&$0) } } label: {
                setNumber(number, warmup: draft?.isWarmup == true, drop: draft?.isDrop == true)
                    .frame(width: Row.number, height: Row.height, alignment: .leading).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isCardio(id))
            .foregroundStyle(isCurrent ? AnyShapeStyle(progress) : AnyShapeStyle(.primary.opacity(0.5)))
            .accessibilityLabel(draft?.isWarmup == true ? "워밍업 세트" : draft?.isDrop == true ? "드롭 세트" : "세트 \(number + 1)")
            .accessibilityHint(draft?.isWarmup == true ? "눌러서 드롭 세트로" : draft?.isDrop == true ? "눌러서 본 세트로" : "눌러서 워밍업으로")
            .accessibilityIdentifier("workout.setKind.\(id).\(offset)")
            previousLabel(previous, number)
            if isCardio(id) {
                cardioTile(Self.minutesText(draft?.minutes), id: id, offset: offset, isCurrent: isCurrent, label: "시간")
                    .frame(width: Row.weight)
                cardioTile(Self.kmText(draft?.km), id: id, offset: offset, isCurrent: isCurrent, label: "거리")
                    .frame(width: Row.reps)
            } else {
                inputTile(WeightUnit.current.number(draft?.weight ?? 0), id: id, offset: offset, isCurrent: isCurrent, kind: "weight")
                    .frame(width: Row.weight)
                inputTile("\(draft?.reps ?? 0)", id: id, offset: offset, isCurrent: isCurrent, kind: "reps")
                    .frame(width: Row.reps)
            }
            // The circle logs this row, the same as the dock button does for the current one.
            Button { log(id, offset: offset) } label: { CheckCircle(state: isCurrent ? .current : .waiting) }
                .buttonStyle(.plain)
                .accessibilityLabel("세트 \(number + 1) 완료")
        }
        .opacity(isCurrent ? 1 : 0.75)
        .contextMenu {
            Button(role: .destructive) { removeRow(id, offset) } label: { Label("이 세트 빼기", systemImage: "minus.circle") }
        }
    }

    private func setNumber(_ number: Int, warmup: Bool, drop: Bool = false) -> some View {
        Group {
            if warmup { Text("W").font(.pg(size: 15, weight: .black)) }
            else if drop { Text("D").font(.pg(size: 15, weight: .black)) }
            else { Text("\(number + 1)").font(PGFont.display(17)) }
        }
    }

    /// Working -> warm-up -> drop -> working.
    private static func cycleKind(_ row: inout SetDraft) {
        if row.isWarmup { row.isWarmup = false; row.isDrop = true }
        else if row.isDrop { row.isDrop = false }
        else { row.isWarmup = true }
    }

    static func minutesText(_ minutes: Double?) -> String {
        guard let minutes, minutes > 0 else { return "-" }
        return minutes.formatted(.number.precision(.fractionLength(0...1)))
    }

    static func kmText(_ km: Double?) -> String {
        guard let km, km > 0 else { return "-" }
        return km.formatted(.number.precision(.fractionLength(0...2)))
    }

    /// A cardio row's time or distance; tap opens the cardio input.
    private func cardioTile(_ value: String, id: String, offset: Int, isCurrent: Bool, label: String) -> some View {
        Button { open(id, offset) } label: {
            Text(value).font(PGFont.display(20)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity).frame(height: Row.height)
                .background(.primary.opacity(isCurrent ? 0.12 : 0.07), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(label) \(value)")
        .accessibilityHint("눌러서 바꾸기")
        .accessibilityIdentifier("cardio.\(label).\(offset)")
    }

    /// Pair with the next exercise in the list, or undo the pair.
    @ViewBuilder
    private func supersetMenu(_ id: String, workout: ActiveWorkout) -> some View {
        if draft.supersets[id] != nil {
            Button { draft.unpair(id) } label: { Label("슈퍼세트 풀기", systemImage: "link.badge.plus") }
                .accessibilityIdentifier("workout.unpair")
        } else if !isCardio(id) {
            let others = workout.exerciseIDs.filter { $0 != id && !isCardio($0) }
            if !others.isEmpty {
                Menu {
                    ForEach(others, id: \.self) { other in
                        Button(store.exercise(id: other)?.displayName ?? other) { draft.pair(id, other) }
                    }
                } label: { Label("슈퍼세트로 묶기", systemImage: "link") }
                .accessibilityIdentifier("workout.superset")
            }
        }
    }

    private func previousLabel(_ previous: [WorkoutSet], _ index: Int) -> some View {
        Text(prevText(previous, index)).font(.pg(size: 12)).lineLimit(1).minimumScaleFactor(0.8).opacity(0.55)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func valueTile(_ text: Text, done: Bool) -> some View {
        text.font(PGFont.display(20)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity).frame(height: Row.height)
            .background(progress.opacity(done ? 0.16 : 0), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    /// A planned row's weight or reps. Tap opens the ruler sheet; a vertical swipe changes the value
    /// in place (2.5 kg or 5 lb, or 1 rep per notch, with a tick each step). Weight is moved in the
    /// user's unit and stored back as kg.
    private func inputTile(_ value: String, id: String, offset: Int, isCurrent: Bool, kind: String) -> some View {
        let isWeight = kind == "weight"
        let unit = WeightUnit.current
        let step: Double = isWeight ? unit.step : 1
        let current = isWeight ? unit.display(plan(for: id)[safe: offset]?.weight ?? 0) : Double(plan(for: id)[safe: offset]?.reps ?? 1)
        return Text(value).font(PGFont.display(20)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            .contentTransition(.numericText(value: current))
            .frame(maxWidth: .infinity).frame(height: Row.height)
            .background(.primary.opacity(isCurrent ? 0.12 : 0.07), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .onTapGesture { open(id, offset) }
            .highPriorityGesture(
                DragGesture(minimumDistance: 10)
                    .onChanged { drag in
                        let start = swipeStart ?? current
                        swipeStart = start
                        let notches = (-drag.translation.height / 18).rounded()
                        let next = max(start + notches * step, isWeight ? 0 : 1)
                        guard abs(next - current) > 0.001 else { return }
                        selected = id
                        self.current[id] = offset
                        WorkoutSound.play(.ratchet)
                        withAnimation(.snappy(duration: 0.15)) {
                            setDraft(id, offset) { draft in
                                if isWeight { draft.weight = unit.kg(from: next) } else { draft.reps = Int(next) }
                            }
                        }
                    }
                    .onEnded { _ in swipeStart = nil }
            )
            .sensoryFeedback(.selection, trigger: current)
            .accessibilityElement()
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(isWeight ? "무게 \(value)\(unit.spoken)" : "횟수 \(value)회")
            .accessibilityHint("눌러서 바꾸기, 위아래로 쓸어서 조절")
            .accessibilityAdjustableAction { direction in
                setDraft(id, offset) { draft in
                    let delta = direction == .increment ? step : -step
                    if isWeight { draft.weight = unit.kg(from: max(unit.display(draft.weight ?? 0) + delta, 0)) } else { draft.reps = max((draft.reps ?? 1) + Int(delta), 1) }
                }
            }
            .accessibilityIdentifier(isCurrent ? "\(kind).tile.current" : "\(kind).tile.\(id).\(offset)")
    }

    private func open(_ id: String, _ offset: Int) {
        selected = id
        current[id] = offset
        editing = EditTarget(exerciseID: id, offset: offset)
    }

    @ViewBuilder
    private func inputSheet(_ target: EditTarget) -> some View {
        if isCardio(target.exerciseID) {
            let id = target.exerciseID, offset = target.offset
            CardioInputSheet(
                exerciseName: store.exercise(id: id)?.displayName ?? id,
                minutes: Binding(get: { plan(for: id)[safe: offset]?.minutes ?? 0 },
                                 set: { v in setDraft(id, offset, carry: false) { $0.minutes = max(v, 0) } }),
                km: Binding(get: { plan(for: id)[safe: offset]?.km ?? 0 },
                            set: { v in setDraft(id, offset, carry: false) { $0.km = max(v, 0) } }))
            .environment(\.theme, theme)
            .preferredColorScheme(theme.colorScheme)
        } else {
            strengthInputSheet(target)
        }
    }

    private func strengthInputSheet(_ target: EditTarget) -> some View {
        let id = target.exerciseID, offset = target.offset
        let exercise = store.exercise(id: id)
        let done = store.activeWorkout?.sets(for: id) ?? []
        let number = done.count + offset
        let previous = previousSets(for: id)[safe: number] ?? done.last
        return SetInputSheet(
            title: "\(number + 1)세트",
            exerciseName: exercise?.displayName ?? id,
            isBarbell: exercise?.equipment == "barbell",
            previous: previous,
            weight: Binding(get: { plan(for: id)[safe: offset]?.weight ?? 0 },
                            set: { v in setDraft(id, offset) { $0.weight = max(v, 0) } }),
            reps: Binding(get: { plan(for: id)[safe: offset]?.reps ?? 1 },
                          set: { v in setDraft(id, offset) { $0.reps = max(v, 1) } }))
        .environment(\.theme, theme)
        .preferredColorScheme(theme.colorScheme)
    }

    // MARK: Progression

    private func suggestion(for id: String) -> ProgressionSuggestion? {
        let target = store.activeWorkout?.routineName.flatMap { name in store.routines.first { $0.name == name } }?.item(for: id)?.reps
        return ProgressionAdvisor(exercises: ExerciseLibrary.byID)
            .suggestion(for: id, sessions: store.sessions, reviews: store.reviews, targetReps: target)
    }

    /// "72.5kg 해 볼 만해요" with a one-tap apply that loads the suggested weight into every planned row.
    private func adviceRow(_ advice: ProgressionSuggestion, exerciseID id: String, pending: [SetDraft]) -> some View {
        let applied = advice.kind != .increase || pending.allSatisfy { $0.weight == advice.weight }
        return HStack(spacing: 10) {
            Image(systemName: advice.kind == .increase ? "arrow.up.right" : "equal").font(.pg(size: 12, weight: .black))
                .frame(width: 26, height: 26)
                .foregroundStyle(theme.onAccent).background(theme.accentColor, in: Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text(advice.headline).font(.pg(size: 14, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                Text(advice.reason).font(.pg(size: 11)).lineLimit(1).minimumScaleFactor(0.8).muted()
            }
            Spacer(minLength: 4)
            if advice.kind == .increase {
                Button {
                    plans[id] = pending.map { SetDraft(weight: advice.weight, reps: $0.reps) }
                } label: {
                    Text(applied ? "적용됨" : "적용").font(.pg(size: 12, weight: .bold)).lineLimit(1).fixedSize()
                        .padding(.horizontal, 12).frame(height: 30)
                        .background(.primary.opacity(applied ? 0.06 : 0.14), in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(applied)
                .accessibilityIdentifier("workout.applyAdvice")
            }
        }
        .padding(10)
        .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func prevText(_ previous: [WorkoutSet], _ index: Int) -> String {
        guard index < previous.count else { return "-" }
        let p = previous[index]
        if p.isCardio { return "\(Self.minutesText(p.durationSeconds.map { $0 / 60 }))분 \(Self.kmText(p.distanceKm))km" }
        return "\(p.weight.kgText) × \(p.reps)\(p.isDrop ? " D" : "")"
    }

    private func draftText(_ draft: SetDraft) -> String {
        if let minutes = draft.minutes {
            return draft.km.map { "\(Self.minutesText(minutes))분 · \(Self.kmText($0))km" } ?? "\(Self.minutesText(minutes))분"
        }
        // No history means a 0 kg draft; "0kg" would read as a logged weight.
        guard let weight = draft.weight, weight > 0 else { return "\(draft.reps ?? 0)회" }
        return "\(weight.kgText) × \(draft.reps ?? 0)"
    }

    // MARK: Dock

    /// One wide button at the bottom. Between sets it logs the current set; after a set the same
    /// button turns into the rest timer, draining like water, with +15초 and 건너뛰기.
    @ViewBuilder
    private func dock(_ workout: ActiveWorkout) -> some View {
        if let id = focusedID(workout) {
            VStack(spacing: 8) {
                if rest != nil, let setID = rpeSetID, workout.sets.contains(where: { $0.id == setID && $0.rpe == nil }) {
                    rpePrompt(setID)
                }
                Group {
                    if let rest {
                    RestWave(timer: rest, fill: Color(hex: dockAccent), ink: Color(hex: theme.textHex(on: dockAccent)),
                             onAdjust: { adjustRest($0) }, onSkip: { self.rest = nil }, onDone: { self.rest = nil })
                        .accessibilityIdentifier("restBar")
                    } else {
                        primaryAction(id, workout: workout)
                    }
                }
            }
            .shadow(color: .black.opacity(0.28), radius: 14, y: 6)
            .padding(.horizontal, PGMetric.screenPadding)
            .padding(.top, 8).padding(.bottom, 2)
            .background(
                LinearGradient(colors: [theme.bg.opacity(0), theme.bg], startPoint: .top, endPoint: .init(x: 0.5, y: 0.3))
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            )
            .sensoryFeedback(.impact(weight: .light), trigger: setCount)
        }
    }

    /// During the rest, one optional tap for how hard the set just felt. It feeds next time's
    /// suggestion and goes away once answered or dismissed.
    private func rpePrompt(_ setID: UUID) -> some View {
        HStack(spacing: 6) {
            Text("방금 세트 RPE").font(.pg(size: 12, weight: .bold)).lineLimit(1).fixedSize()
            Spacer(minLength: 4)
            ForEach([7.0, 8, 9, 10], id: \.self) { value in
                Button {
                    store.setRPE(value, forSet: setID)
                    rpeSetID = nil
                } label: {
                    Text(value.formatted(.number.precision(.fractionLength(0)))).font(.pg(size: 14, weight: .bold)).monospacedDigit()
                        .frame(width: 38, height: 34)
                        .background(.primary.opacity(0.12), in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("RPE \(Int(value))")
            }
            Button { rpeSetID = nil } label: {
                Image(systemName: "xmark").font(.pg(size: 11, weight: .bold)).frame(width: 28, height: 34).opacity(0.5)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("RPE 남기지 않기")
        }
        .sensoryFeedback(.selection, trigger: rpeSetID)
        .padding(.leading, 16).padding(.trailing, 8).padding(.vertical, 6)
        .foregroundStyle(theme.text)
        .background(theme.bg.opacity(0.96), in: Capsule())
        .overlay(Capsule().stroke(theme.text.opacity(0.1), lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("workout.rpePrompt")
    }

    @ViewBuilder
    private func primaryAction(_ id: String, workout: ActiveWorkout) -> some View {
        let pending = plan(for: id)
        let index = min(current[id] ?? 0, max(pending.count - 1, 0))
        if let draft = pending[safe: index] {
            dockButton(id: "workout.checkSet", action: { log(id, offset: index) }) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(isCardio(id) ? "기록 완료" : "\(workout.sets(for: id).count + index + 1)세트 완료").font(.pg(size: 18, weight: .black))
                    Text(draftText(draft)).font(.pg(size: 13, weight: .bold)).opacity(0.75)
                }
            }
        } else if let next = workout.exerciseIDs.first(where: { $0 != id && !plan(for: $0).isEmpty }) {
            dockButton(id: "workout.nextExercise", action: { selected = next }) {
                HStack(spacing: 8) {
                    Text("다음 종목").font(.pg(size: 13, weight: .bold)).opacity(0.75)
                    Text(store.exercise(id: next)?.displayName ?? next).font(.pg(size: 17, weight: .black))
                }
            }
        } else {
            dockButton(id: "workout.finishBottom", action: finish) {
                PGIconLabel(title: "운동 마치기", icon: .flag, size: 18).font(.pg(size: 18, weight: .black))
            }
        }
    }

    private func dockButton(id: String, action: @escaping () -> Void, @ViewBuilder label: () -> some View) -> some View {
        Button(action: action) {
            label().lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity).frame(height: 64)
                // The accent, like every primary button, unless it vanishes into the background (LEMON's black on black).
                .foregroundStyle(Color(hex: theme.textHex(on: dockAccent)))
                .background(Color(hex: dockAccent), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private var dockAccent: UInt32 { Theme.contrast(theme.accent, theme.background) >= 1.5 ? theme.accent : theme.card }

    // MARK: Plan

    /// Planned rows for an exercise: what was set up here; else the routine's target sets and reps,
    /// with last time's weights; else last time's sets (at least three).
    private func plan(for id: String) -> [SetDraft] {
        if let rows = plans[id] { return rows }
        let done = store.activeWorkout?.sets(for: id) ?? []
        let previous = previousSets(for: id)
        // Cardio: one entry, last time's time and distance (20 minutes the first time).
        if isCardio(id) {
            guard done.isEmpty else { return [] }
            let last = previous.last
            return [SetDraft(weight: 0, reps: 1, minutes: last?.durationSeconds.map { $0 / 60 } ?? 20, km: last?.distanceKm)]
        }
        let target = store.activeWorkout?.routineName.flatMap { name in store.routines.first { $0.name == name } }?.item(for: id)
        let total = target?.sets ?? max(previous.count, 3)
        guard done.count < total else { return [] }
        return (done.count..<total).map { index in
            let reference = index < previous.count ? previous[index] : (done.last ?? previous.last)
            // Last time's warm-ups come back as warm-ups, with their own weight and reps.
            let warmup = index < previous.count && previous[index].isWarmup
            // A routine's target weight wins for working sets; otherwise last time's weight.
            let weight = warmup ? reference?.weight : target?.weightKg ?? reference?.weight
            // Last time's drop sets come back as drop sets with their own lighter weight.
            let drop = index < previous.count && previous[index].isDrop
            if drop { return SetDraft(weight: reference?.weight ?? 0, reps: reference?.reps ?? 10, isDrop: true) }
            return SetDraft(weight: weight ?? 0, reps: warmup ? reference?.reps ?? 10 : target?.reps ?? reference?.reps ?? 10,
                            isWarmup: warmup)
        }
    }

    private func setDraft(_ id: String, _ offset: Int, carry: Bool = true, _ change: (inout SetDraft) -> Void) {
        var rows = plan(for: id)
        guard rows.indices.contains(offset) else { return }
        change(&rows[offset])
        // A weight change carries to the working sets after it, the way people actually load the bar.
        if carry, !rows[offset].isWarmup, !rows[offset].isDrop {
            for later in rows.indices where later > offset && !rows[later].isWarmup && !rows[later].isDrop { rows[later].weight = rows[offset].weight }
        }
        plans[id] = rows
    }

    private func addRow(_ id: String) {
        var rows = plan(for: id)
        if isCardio(id) {
            let last = rows.last ?? store.activeWorkout?.sets(for: id).last.map { SetDraft(minutes: $0.durationSeconds.map { $0 / 60 }, km: $0.distanceKm) }
            rows.append(SetDraft(weight: 0, reps: 1, minutes: last?.minutes ?? 10, km: nil))
            plans[id] = rows
            return
        }
        let last = rows.last ?? store.activeWorkout?.sets(for: id).last.map { SetDraft(weight: $0.weight, reps: $0.reps) } ?? SetDraft(weight: 0, reps: 10)
        rows.append(SetDraft(weight: last.weight, reps: last.reps))
        plans[id] = rows
    }

    private func removeLastRow(_ id: String) {
        var rows = plan(for: id)
        guard !rows.isEmpty else { return }
        rows.removeLast()
        plans[id] = rows
    }

    private func removeRow(_ id: String, _ offset: Int) {
        var rows = plan(for: id)
        guard rows.indices.contains(offset) else { return }
        rows.remove(at: offset)
        plans[id] = rows
        current[id] = min(current[id] ?? 0, max(rows.count - 1, 0))
    }

    private func log(_ id: String, offset: Int) {
        var rows = plan(for: id)
        guard rows.indices.contains(offset) else { return }
        let draft = rows[offset]
        guard let set = try? addSet(id, draft) else { return }
        rpeSetID = set.isWarmup || set.isCardio ? nil : set.id
        WorkoutSound.play(.pop)
        rows.remove(at: offset)
        plans[id] = rows
        current[id] = min(offset, max(rows.count - 1, 0))
        afterSet(id, nextIsDrop: rows[safe: current[id] ?? 0]?.isDrop == true, wasCardio: set.isCardio)
    }

    private func addSet(_ id: String, _ draft: SetDraft) throws -> WorkoutSet {
        if isCardio(id) {
            return try store.addSet(exerciseID: id, weight: 0, reps: 1, durationSeconds: (draft.minutes ?? 0) * 60, distanceKm: draft.km)
        }
        return try store.addSet(exerciseID: id, weight: draft.weight ?? 0, reps: max(draft.reps ?? 0, 1), isWarmup: draft.isWarmup, isDrop: draft.isDrop)
    }

    /// What comes after a logged set: straight on to a drop set or the superset partner, otherwise the rest timer.
    private func afterSet(_ id: String, nextIsDrop: Bool, wasCardio: Bool) {
        if nextIsDrop || wasCardio { rest = nil; return }
        if let partner = draft.supersets[id], let workout = store.activeWorkout {
            let mine = workout.sets(for: id).count, theirs = workout.sets(for: partner).count
            // The partner is behind: go do its set now, no rest in between.
            if !plan(for: partner).isEmpty, theirs < mine {
                rest = nil
                selected = partner
                return
            }
            // The pair is level: rest, then start the pair again from the one that leads the list.
            let first = workout.exerciseIDs.first { $0 == id || $0 == partner } ?? id
            if !plan(for: first).isEmpty { selected = first }
        }
        rest = RestTimer(end: .now.addingTimeInterval(Double(restSeconds)), length: Double(restSeconds))
    }

    /// Logs every remaining planned row of one exercise.
    private func completeExercise(_ id: String) {
        for draft in plan(for: id) { _ = try? addSet(id, draft) }
        plans[id] = []
        rest = RestTimer(end: .now.addingTimeInterval(Double(restSeconds)), length: Double(restSeconds))
    }

    /// Takes a logged set back into the plan so it can be corrected.
    private func editSet(_ set: WorkoutSet) {
        var rows = plan(for: set.exerciseID)
        store.removeSet(id: set.id)
        if rpeSetID == set.id { rpeSetID = nil }
        rows.insert(SetDraft(weight: set.weight, reps: set.reps, isWarmup: set.isWarmup, isDrop: set.isDrop,
                             minutes: set.durationSeconds.map { $0 / 60 }, km: set.distanceKm), at: 0)
        plans[set.exerciseID] = rows
        current[set.exerciseID] = 0
        selected = set.exerciseID
    }

    /// Sets of the most recent finished session that included the exercise.
    private func previousSets(for id: String) -> [WorkoutSet] {
        // Asked for by every row on every redraw; the store indexes all exercises once per data change.
        store.lastSets(for: id)
    }

    /// Everything the outside view shows; a change in any of it pushes an update.
    private struct ActivitySignature: Hashable {
        var focused: String?
        var done: Int
        var pending: Int
        var restEnd: Date?
        var startDate: Date?
        var pausedAt: Date?
    }

    private var activitySignature: ActivitySignature {
        guard let workout = store.activeWorkout else { return ActivitySignature(done: 0, pending: 0) }
        let id = focusedID(workout)
        return ActivitySignature(focused: id, done: id.map { workout.sets(for: $0).count } ?? 0, pending: id.map { plan(for: $0).count } ?? 0,
                                 restEnd: rest?.end, startDate: workout.startDate, pausedAt: workout.pausedAt)
    }

    private func syncActivity() {
        guard let workout = store.activeWorkout else { return RestAlerts.clear() }
        let id = focusedID(workout)
        let done = id.map { workout.sets(for: $0).count } ?? 0
        let pending = id.map { plan(for: $0).count } ?? 0
        let next = pending > 0 || id == nil
            ? "\(done + 1)세트 다음"
            : workout.exerciseIDs.first { $0 != id && !plan(for: $0).isEmpty }.flatMap { store.exercise(id: $0)?.displayName }.map { "다음 \($0)" } ?? "마지막 세트까지 끝"
        let state = RestActivityAttributes.ContentState(
            startDate: workout.startDate, pausedAt: workout.pausedAt, restEnd: rest?.end,
            exerciseName: id.flatMap { store.exercise(id: $0)?.displayName } ?? workout.routineName ?? "자유 운동",
            setLabel: pending == 0 ? "완료" : "\(done + 1)/\(done + pending)세트", nextLabel: next)
        RestAlerts.sync(state, routineName: workout.routineName ?? "자유 운동")
    }

    private func adjustRest(_ delta: TimeInterval) {
        guard var current = rest else { return }
        current.end = max(current.end.addingTimeInterval(delta), .now)
        current.length = max(current.length + delta, 15)
        rest = current
    }

    /// Index of the set that beats every earlier session's best estimated 1RM for the exercise, if any.
    private func recordSetIndex(_ id: String, sets: [WorkoutSet]) -> Int? {
        // Cached in the store: this runs on every redraw of the set table.
        guard let history = store.personalRecords[id]?.bestE1RM?.value, !sets.isEmpty else { return nil }
        let analyzer = PersonalRecordAnalyzer(exercises: ExerciseLibrary.byID, bodyweightKg: store.bodyCompositions.first?.weightKg)
        let scored = sets.enumerated().compactMap { i, s in analyzer.e1RM(of: s).map { (i, $0) } }
        guard let best = scored.max(by: { $0.1 < $1.1 }), best.1 > history else { return nil }
        return best.0
    }
}

/// Elapsed workout time. Frozen while paused, and at 0:00 for an empty workout until its first set.
struct WorkoutClock: View {
    let workout: ActiveWorkout
    var size: CGFloat = 15

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let waiting = workout.routineName == nil && workout.sets.isEmpty
            let end = workout.pausedAt ?? context.date
            let seconds = waiting ? 0 : Int(max(end.timeIntervalSince(workout.startDate), 0))
            HStack(spacing: 5) {
                if workout.pausedAt != nil { PGIconView(icon: .pause, size: size * 0.7) }
                Text(seconds >= 3600 ? String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
                                     : String(format: "%d:%02d", seconds / 60, seconds % 60))
                    .font(PGFont.display(size)).monospacedDigit().lineLimit(1)
            }
        }
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}

private extension Theme {
    /// Icon color on `cardBar`.
    var onCardBar: Color { Theme.contrast(accent, card) >= 2.8 ? onAccent : cardColor }
}

private struct PRBadge: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Text("PR").font(.pg(size: 9, weight: .black))
            .padding(.horizontal, 4).padding(.vertical, 1)
            .foregroundStyle(theme.onCardBar)
            .background(theme.cardBar, in: RoundedRectangle(cornerRadius: 4))
    }
}

/// Short status under the exercise name, in the progress color.
private struct CheerLine: View {
    @Environment(\.theme) private var theme
    let text: String

    var body: some View {
        Text(text).font(.pg(size: 13, weight: .bold)).lineLimit(1).foregroundStyle(theme.cardBar)
    }
}

/// Large round check at the end of a set row.
private struct CheckCircle: View {
    enum State { case done, current, waiting }
    @Environment(\.theme) private var theme
    let state: State

    var body: some View {
        Image(systemName: "checkmark").font(.pg(size: 17, weight: .black))
            .foregroundStyle(state == .done ? AnyShapeStyle(theme.onCardBar) : AnyShapeStyle(.primary.opacity(state == .current ? 0.7 : 0.3)))
            .frame(width: 44, height: 44)
            .background {
                if state == .done { Circle().fill(theme.cardBar) } else { Circle().fill(.primary.opacity(0.08)) }
            }
            .overlay {
                if state == .current { Circle().strokeBorder(theme.cardBar, lineWidth: 2) }
            }
            .contentShape(Circle())
    }
}

/// "2/3" on a folded exercise; a filled check once every set is done.
private struct ProgressMark: View {
    @Environment(\.theme) private var theme
    let done: Int
    let total: Int

    var body: some View {
        if total > 0 && done == total {
            Image(systemName: "checkmark").font(.pg(size: 13, weight: .black))
                .foregroundStyle(theme.onCardBar)
                .frame(width: 30, height: 30).background(theme.cardBar, in: Circle())
        } else {
            ZStack {
                Circle().stroke(.primary.opacity(0.14), lineWidth: 3)
                Circle().trim(from: 0, to: total > 0 ? Double(done) / Double(total) : 0)
                    .stroke(theme.cardBar, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(done)/\(total)").font(.pg(size: 10, weight: .black)).monospacedDigit()
            }
            .frame(width: 38, height: 38)
        }
    }
}

/// The set button turned rest timer: a solid capsule in the accent with the time left in big numbers,
/// −15, +15 and 건너뛰기 on the right, and a thin line along the bottom that runs down with the rest.
/// Closes itself shortly after reaching zero.
private struct RestWave: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let timer: ActiveWorkoutView.RestTimer
    let fill: Color
    let ink: Color
    let onAdjust: (TimeInterval) -> Void
    let onSkip: () -> Void
    let onDone: () -> Void

    var body: some View {
        // The line glides at 15 fps (smooth enough for a 3 pt line, half the battery of 30); with reduced
        // motion it steps once a second, like the number.
        TimelineView(.animation(minimumInterval: reduceMotion ? 1 : 1.0 / 15, paused: false)) { context in
            let remaining = max(timer.end.timeIntervalSince(context.date), 0)
            let fraction = timer.length > 0 ? remaining / timer.length : 0
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(remaining == 0 ? "휴식 끝" : "휴식").font(.pg(size: 11, weight: .bold)).opacity(0.75)
                    Text(Self.format(remaining)).font(PGFont.display(24)).monospacedDigit().lineLimit(1)
                }
                .accessibilityHidden(true)
                Spacer(minLength: 4)
                chip("−15", width: 52) { onAdjust(-15) }
                    .accessibilityLabel("휴식 15초 줄이기").accessibilityIdentifier("workout.subtractRest")
                chip("+15", width: 52) { onAdjust(15) }
                    .accessibilityLabel("휴식 15초 더하기").accessibilityIdentifier("workout.addRest")
                chip("건너뛰기", width: 76, action: onSkip)
                    .accessibilityLabel("휴식 건너뛰기").accessibilityIdentifier("workout.skipRest")
            }
            .padding(.leading, 22).padding(.trailing, 10)
            .frame(height: 64)
            .foregroundStyle(ink)
            .background(fill, in: Capsule())
            .overlay(alignment: .bottom) {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(ink.opacity(0.25))
                        Capsule().fill(ink).frame(width: proxy.size.width * fraction)
                    }
                }
                .frame(height: 3)
                .padding(.horizontal, 24).padding(.bottom, 6)
                .accessibilityHidden(true)
            }
            .onChange(of: Int(remaining.rounded(.up))) { _, left in
                if (1...3).contains(left) { WorkoutSound.play(.tick) } else if left == 0 { WorkoutSound.play(.chime) }
            }
            // The phone buzzes when the rest is over, in place of the notification that stays quiet in the app.
            .sensoryFeedback(.success, trigger: remaining == 0) { _, over in over }
            .task(id: remaining == 0) { if remaining == 0 { try? await Task.sleep(for: .seconds(1.2)); onDone() } }
        }
        .accessibilityElement(children: .contain)
    }

    /// Chip in a lighter tone of the capsule's ink, readable on the solid fill.
    private func chip(_ title: String, width: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.pg(size: 13, weight: .bold)).lineLimit(1).fixedSize().monospacedDigit()
                .frame(width: width, height: 40)
                .foregroundStyle(ink)
                .background(ink.opacity(0.16), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    static func format(_ seconds: TimeInterval) -> String {
        let s = Int(seconds.rounded(.up))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
