import SwiftUI

struct HomeView: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    let onStart: () -> Void
    @State private var selectedDay: DaySelection?

    var body: some View {
        NavigationStack {
            PGScreen(title: "HOME") {
                todayCard
                if store.sessions.isEmpty { firstRunHint }
                StickerCalendar(store: store) { day in if day <= .now { selectedDay = DaySelection(date: day) } }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .sheet(item: $selectedDay) { DayDetailSheet(store: store, day: $0.date) }
    }

    /// Above an empty calendar on the first days: what will appear there, and how to fill in a day already done.
    private var firstRunHint: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("첫 운동을 마치면 그날 든 무게만큼의 스티커가 이 달력에 붙어요").font(PGFont.bodyBold)
                .fixedSize(horizontal: false, vertical: true)
            Text("이미 한 운동은 날짜를 눌러 적을 수 있어요").font(.pg(size: 13)).muted()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
        .accessibilityIdentifier("home.firstRunHint")
    }

    // MARK: Today

    /// What today is about in one row that keeps the same figure, title block and action slot in every state,
    /// so the card is the same height and the way on is always on the right.
    @ViewBuilder
    private var todayCard: some View {
        let doneToday = store.sessions(on: .now)
        if let session = doneToday.first {
            Button { selectedDay = DaySelection(date: .now) } label: {
                todayRow(figure: MuscleFigure(levels: store.todayMuscleLevels(), height: 96), title: "운동 완료", extra: routineTitle(for: session),
                         meta: ["\(Set(session.sets.map(\.exerciseID)).count)종목", "\(doneToday.flatMap(\.sets).count)세트"]) {
                    PGNumber(value: doneToday.reduce(0) { $0 + $1.volume }.weightNumber, unit: WeightUnit.current.symbol, size: 32)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("오늘 운동 기록 보기")
            .accessibilityIdentifier("home.today")
        } else if let routine = store.todayRoutine {
            let sets = routine.items.reduce(0) { $0 + $1.sets }
            let levels = store.muscleLevels(for: routine)
            todayRow(figure: MuscleFigure(levels: levels, sides: MuscleFigure.mainSide(levels), height: 96), title: routine.name, extra: nil,
                     meta: ["\(routine.items.count)종목", "\(sets)세트", "약 \(store.estimatedMinutes(sets: sets))분"]) {
                // Named after the routine in its label, so it reads differently from the tab bar's 시작.
                Button(action: startToday) { Label("시작", systemImage: "play.fill").font(.pg(size: 16, weight: .bold)) }
                    .padding(.horizontal, 20).frame(height: 48)
                    .foregroundStyle(theme.onActionFill).background(theme.actionFill, in: Capsule())
                    .accessibilityLabel("\(routine.name) 시작")
                    .accessibilityIdentifier("home.start")
            }
        } else {
            todayRow(figure: Image("Brand/mm_apose").resizable().scaledToFit().frame(height: 96), title: store.isRestDay ? "쉬는 날" : "루틴이 없어요",
                     extra: nil, meta: []) {
                Button(action: onStart) { Text("빈 운동 시작").font(.pg(size: 15, weight: .bold)) }
                    .padding(.horizontal, 18).frame(height: 48)
                    .foregroundStyle(theme.cardText).background(.primary.opacity(0.12), in: Capsule())
                    .accessibilityIdentifier("home.startEmpty")
            }
        }
    }

    private func todayRow<Figure: View, Action: View>(figure: Figure, title: String, extra: String?, meta: [String],
                                                      @ViewBuilder action: () -> Action) -> some View {
        HStack(spacing: 12) {
            figure
            VStack(alignment: .leading, spacing: 3) {
                Text("오늘").font(.pg(size: 14, weight: .bold)).muted()
                Text(title).font(.pg(size: 24, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
                if let extra {
                    Text(extra).font(.pg(size: 14, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                        .foregroundStyle(theme.onActionFill)
                        .padding(.horizontal, 12).padding(.vertical, 4)
                        .background(theme.actionFill, in: Capsule())
                }
                if !meta.isEmpty { MetaLine(meta) }
            }
            Spacer(minLength: 4)
            action()
        }
        .frame(minHeight: 96)
        .contentShape(Rectangle())
        .pgCard(padding: 18)
    }

    /// The routine a finished session came from. Sessions do not keep their routine, so this is the routine
    /// sharing the most exercises with it (today's on a tie); no match reads as a free workout.
    private func routineTitle(for session: WorkoutSession) -> String {
        let done = Set(session.sets.map(\.exerciseID))
        var best: (name: String, score: Int)?
        for routine in store.routines {
            let overlap = done.intersection(routine.exerciseIDs).count
            guard overlap > 0, overlap * 2 >= done.count else { continue }
            let score = overlap * 2 + (routine.id == store.todayRoutine?.id ? 1 : 0)
            if score > (best?.score ?? 0) { best = (routine.name, score) }
        }
        return best?.name ?? "자유 운동"
    }

    private func startToday() {
        guard let routine = store.todayRoutine else { return onStart() }
        if (try? store.startWorkout(from: routine)) == nil { onStart() }
    }
}

struct DaySelection: Identifiable {
    let date: Date
    var id: Date { date }
}

/// One calendar day as a diary page: the stickers earned that day large at the top, then each
/// session with what it equaled, a summary, its records and a one-line note.
struct DayDetailSheet: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    let day: Date
    @State private var sharing: WorkoutSession?
    @State private var deleting: WorkoutSession?
    @State private var editing: EditorTarget?

    /// The editor for one workout, or for a new one on this day.
    struct EditorTarget: Identifiable {
        let session: WorkoutSession?
        var id: String { session?.id.uuidString ?? "new" }
    }

    var body: some View {
        let sessions = store.sessions(on: day)
        let stickers = store.stickers(on: day)
        ZStack {
            theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: PGMetric.gap) {
                    Text(day.formatted(.ko.month().day().weekday(.wide))).font(PGFont.question)
                    if !stickers.isEmpty { stickerStrip(stickers) }
                    if sessions.isEmpty {
                        Text("이날은 기록이 없어요").muted().frame(maxWidth: .infinity).padding(.top, 16)
                    }
                    ForEach(sessions) { session in
                        DaySessionCard(store: store, session: session, onShare: { sharing = session },
                                       onEdit: { editing = EditorTarget(session: session) }, onDelete: { deleting = session })
                    }
                    // For the day the phone stayed in the locker.
                    Button { editing = EditorTarget(session: nil) } label: {
                        PGIconLabel(title: sessions.isEmpty ? "이날 한 운동 적기" : "운동 하나 더 적기", icon: .plus).font(PGFont.bodyBold)
                            .frame(maxWidth: .infinity).frame(height: 50)
                            .background(.primary.opacity(0.08), in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("day.addWorkout")
                }
                .padding(PGMetric.screenPadding)
                .foregroundStyle(theme.text)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .fullScreenCover(item: $sharing) { session in
            ShareStudioView(content: ShareContent(session: session, store: store), store: store)
                .environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
        .sheet(item: $editing) { target in
            SessionEditorView(store: store, session: target.session, day: day)
                .environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
        .confirmationDialog("이 기록을 삭제할까요?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible, presenting: deleting) { session in
            Button("기록 삭제", role: .destructive) { store.deleteSession(id: session.id) }
            Button("취소", role: .cancel) {}
        } message: { session in
            let count = store.reviews[session.id]?.stickerIDs.count ?? 0
            Text(count > 0 ? "이 운동으로 받은 스티커 \(count)장도 함께 사라지고, 되돌릴 수 없어요." : "되돌릴 수 없어요.")
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    /// The day's stickers, big and slightly tilted like they were stuck on a diary page.
    private func stickerStrip(_ stickers: [Sticker]) -> some View {
        HStack(spacing: -10) {
            ForEach(Array(stickers.prefix(4).enumerated()), id: \.element.id) { index, sticker in
                StickerArt.image(sticker.imageName).resizable().scaledToFit().frame(height: stickers.count == 1 ? 132 : 104)
                    .rotationEffect(.degrees(Double(index * 11 % 17) - 8))
                    .shadow(color: .black.opacity(0.4), radius: 3, y: 2)
                    .accessibilityLabel(sticker.nameKo)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
    }

    /// "105kg  5 5 5" when every set shares a weight, otherwise each set in turn.
    static func summary(_ sets: [WorkoutSet]) -> String {
        if sets.contains(where: \.isCardio) {
            let minutes = sets.compactMap(\.durationSeconds).reduce(0, +) / 60
            let km = sets.compactMap(\.distanceKm).reduce(0, +)
            return ["\(ActiveWorkoutView.minutesText(minutes))분", km > 0 ? "\(ActiveWorkoutView.kmText(km))km" : nil].compactMap { $0 }.joined(separator: "  ")
        }
        let weights = Set(sets.map(\.weight))
        let w = { (v: Double) in WeightUnit.current.number(v) }
        if weights.count == 1, let weight = weights.first {
            return "\(w(weight))\(WeightUnit.current.symbol)  " + sets.map { "\($0.reps)" }.joined(separator: " ")
        }
        return sets.map { "\(w($0.weight))x\($0.reps)" }.joined(separator: "  ")
    }
}

/// One session on the day sheet.
private struct DaySessionCard: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    let session: WorkoutSession
    let onShare: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    @State private var memo = ""
    @FocusState private var editing: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let phrase = equalPhrase {
                Text(phrase).font(PGFont.title).lineLimit(2)
            }
            HStack(alignment: .firstTextBaseline) {
                PGNumber(value: session.volume.weightNumber, unit: WeightUnit.current.symbol, size: 24)
                Spacer()
                MetaLine(["\(Set(session.sets.map(\.exerciseID)).count)종목", "\(session.sets.count)세트"])
            }
            if !records.isEmpty {
                FlowLayout(spacing: 6) {
                    ForEach(records) { r in
                        Text("PR \(store.exercise(id: r.exerciseID)?.displayName ?? r.exerciseID) \(r.current.kgText)")
                            .font(.pg(size: 11, weight: .bold)).lineLimit(1)
                            .padding(.horizontal, 9).padding(.vertical, 4)
                            .foregroundStyle(theme.onAccent).background(theme.accentColor, in: Capsule())
                    }
                }
            }
            ForEach(WorkoutStore.groupedByExercise(session.sets), id: \.exerciseID) { group in
                HStack(alignment: .top) {
                    Text(store.exercise(id: group.exerciseID)?.displayName ?? group.exerciseID).font(.pg(size: 14, weight: .bold))
                    Spacer()
                    Text(DayDetailSheet.summary(group.sets)).font(.pg(size: 13)).monospacedDigit().muted()
                }
            }
            memoField
            HStack {
                Button(action: onShare) { Label("공유 카드", systemImage: "square.and.arrow.up").font(.pg(size: 13, weight: .bold)) }
                Spacer()
                Button(action: onEdit) { Label("수정", systemImage: "pencil").font(.pg(size: 13, weight: .bold)) }
                    .accessibilityIdentifier("day.edit")
                    .padding(.trailing, 12)
                Button(role: .destructive, action: onDelete) { Text("기록 삭제").font(.pg(size: 13, weight: .bold)) }
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("day.delete")
            }
        }
        .pgCard()
        .onAppear { memo = store.reviews[session.id]?.memo ?? "" }
        .onChange(of: editing) { _, isEditing in if !isEditing { store.setMemo(memo, for: session.id) } }
    }

    /// The session sticker's comparison: "북극곰 1마리만큼 들었어요!".
    private var equalPhrase: String? {
        let ids = store.reviews[session.id]?.stickerIDs ?? []
        guard let sticker = ids.compactMap({ StickerCatalog.byID[$0] }).first(where: { StickerBook.band(forTier: StickerBook.tier(forKg: $0.kg)) == .session })
        else { return nil }
        let count = max(1, Int(session.volume / sticker.kg))
        return "\(sticker.nameKo) \(count.formatted())\(sticker.counter)만큼 들었어요!"
    }

    /// Worked out once per change of the data, not on every redraw (typing in the note redraws this card).
    private var records: [NewRecord] {
        store.memoized("dayRecords.\(session.id)") {
            PersonalRecordAnalyzer().newRecords(in: session, history: store.sessions)
                .filter { $0.kind == .e1RM || $0.kind == .heaviestWeight }
                .reduce(into: [NewRecord]()) { kept, r in if !kept.contains(where: { $0.exerciseID == r.exerciseID }) { kept.append(r) } }
        }
    }

    private var memoField: some View {
        HStack(spacing: 8) {
            Image(systemName: "pencil").font(.pg(size: 12, weight: .bold)).opacity(0.5)
            TextField("한 줄 메모", text: $memo)
                .font(.pg(size: 14))
                .focused($editing)
                .submitLabel(.done)
                .onSubmit { editing = false }
                .accessibilityIdentifier("day.memo")
        }
        .padding(.top, 8)
        .overlay(alignment: .top) {
            DashedRule().stroke(.primary.opacity(0.18), style: StrokeStyle(lineWidth: 1, dash: [3, 3])).frame(height: 1)
        }
    }
}

/// A horizontal line through the middle of its frame, for dashed rules (a stroked dash is one path; a mask of
/// sixty rectangles was an offscreen pass).
struct DashedRule: Shape {
    func path(in rect: CGRect) -> Path {
        Path { $0.move(to: CGPoint(x: rect.minX, y: rect.midY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) }
    }
}
