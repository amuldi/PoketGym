import SwiftUI

struct HomeView: View {
    @Environment(\.theme) private var theme
    @Environment(AppNavigator.self) private var navigator
    let store: WorkoutStore
    let onStart: () -> Void
    @State private var selectedDay: DaySelection?
    @State private var editingProfile = false

    var body: some View {
        NavigationStack {
            PGScreen(title: "HOME", trailing: { avatar }) {
                todayCard
                StickerCalendar(store: store) { selectedDay = DaySelection(date: $0) }
                Button { navigator.showInsight(.training) } label: { weekCard }
                    .buttonStyle(.plain).accessibilityIdentifier("home.week")
                Button { navigator.showMyPage(.stickers) } label: { recentCard }
                    .buttonStyle(.plain).accessibilityIdentifier("home.recent")
                Button { navigator.showMyPage(.titles) } label: { titleCard }
                    .buttonStyle(.plain).accessibilityIdentifier("home.title")
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .sheet(item: $selectedDay) { DayDetailSheet(store: store, day: $0.date) }
        .sheet(isPresented: $editingProfile) { ProfileEditView(store: store).environment(\.theme, theme).preferredColorScheme(theme.colorScheme) }
    }

    private var avatar: some View {
        Button { editingProfile = true } label: { ProfileAvatar(size: 38) }
            .buttonStyle(.plain)
            .accessibilityLabel("프로필 편집")
            .accessibilityIdentifier("home.profile")
    }

    // MARK: Today

    @ViewBuilder
    private var todayCard: some View {
        let doneToday = store.sessions(on: .now)
        if let session = doneToday.first {
            let levels = store.todayMuscleLevels()
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text("오늘").font(PGFont.label).muted()
                    Text("운동 완료").font(PGFont.title)
                    PGNumber(value: doneToday.reduce(0) { $0 + $1.volume }.formatted(.number.precision(.fractionLength(0))), unit: "kg", size: 26)
                    MetaLine(["\(doneToday.flatMap(\.sets).count)세트", "\(Set(session.sets.map(\.exerciseID)).count)종목"])
                }
                Spacer()
                MuscleFigure(levels: levels, height: 84)
            }
            .pgCard()
        } else if let routine = store.todayRoutine {
            VStack(spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("오늘").font(PGFont.label).muted()
                        Text(routine.name).font(PGFont.title)
                        MetaLine(["\(routine.exerciseIDs.count)종목", "\(routine.exerciseIDs.count * 3)세트"])
                    }
                    Spacer()
                    MuscleFigure(levels: store.muscleLevels(for: routine), height: 76)
                }
                Button(action: startToday) { Label("운동 시작", systemImage: "play.fill") }
                    .buttonStyle(PGButtonStyle())
                    .accessibilityIdentifier("home.start")
            }
            .pgCard()
        } else if store.isRestDay {
            HStack(spacing: 14) {
                Image("Brand/pose_side").resizable().scaledToFit().frame(height: 84)
                VStack(alignment: .leading, spacing: 8) {
                    Text("오늘").font(PGFont.label).muted()
                    Text("쉬는 날").font(PGFont.title)
                    Button("빈 운동 시작", action: onStart).font(.system(size: 13, weight: .bold)).underline()
                }
                Spacer()
            }
            .pgCard()
        } else {
            VStack(spacing: 12) {
                Text("루틴이 없어요").font(PGFont.title)
                Button("빈 운동 시작", action: onStart).buttonStyle(PGButtonStyle())
            }
            .pgCard()
        }
    }

    private func startToday() {
        guard let routine = store.todayRoutine else { return onStart() }
        if (try? store.startWorkout(from: routine)) == nil { onStart() }
    }

    // MARK: Week

    private var weekCard: some View {
        let week = store.weekTotalKg(containing: .now)
        let next = store.stickerBook.nextTier(.weekly, after: week)
        return HStack(spacing: 14) {
            SilhouetteFill(progress: next.map { week / $0 } ?? 1, onCard: true)
                .frame(width: 34, height: 52)
            VStack(alignment: .leading, spacing: 4) {
                Text("이번 주").font(PGFont.label).muted()
                PGNumber(value: week.formatted(.number.precision(.fractionLength(0))), unit: "kg", size: 24)
            }
            Spacer()
            if let next {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("다음 스티커").font(PGFont.label).muted()
                    Text((next - week).kgText).font(.system(size: 13, weight: .bold))
                }
            }
            PGChevron()
        }
        .pgCard()
        .accessibilityElement(children: .combine)
    }
}

extension HomeView {
    /// Newest stickers, so the home screen shows the collection growing.
    @ViewBuilder
    var recentCard: some View {
        let stickers = store.recentStickers(limit: 6)
        if !stickers.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack { Text("최근 획득").font(PGFont.label).muted(); Spacer(); PGChevron() }
                HStack(spacing: 6) {
                    ForEach(Array(stickers.enumerated()), id: \.element.id) { index, sticker in
                        Image(sticker.imageName).resizable().scaledToFit()
                            .frame(maxWidth: .infinity).frame(height: 52)
                            .rotationEffect(.degrees(Double(index * 11 % 17) - 8))
                    }
                }
            }
            .pgCard()
        }
    }

    /// The title closest to being earned.
    @ViewBuilder
    var titleCard: some View {
        let progress = store.titleProgress
        let earned = Set(store.earnedTitles.map(\.id))
        let next = StickerTitles.all().filter { !earned.contains($0.id) }
            .map { ($0, StickerTitles.progress(of: $0, progress)) }
            .max { $0.1.fraction < $1.1.fraction }
        if let (title, p) = next {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("다음 칭호").font(PGFont.label).muted()
                    Spacer()
                    Text(p.label).font(.system(size: 12, weight: .bold)).monospacedDigit().muted()
                    PGChevron()
                }
                Text(title.name).font(PGFont.title)
                PGBar(fraction: p.fraction, onCard: true)
            }
            .pgCard()
        }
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
                        Text("기록이 없어요").muted().frame(maxWidth: .infinity).padding(.top, 24)
                    }
                    ForEach(sessions) { session in
                        DaySessionCard(store: store, session: session, onShare: { sharing = session }, onDelete: { deleting = session })
                    }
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
                Image(sticker.imageName).resizable().scaledToFit().frame(height: stickers.count == 1 ? 132 : 104)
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
        let weights = Set(sets.map(\.weight))
        let w = { (v: Double) in v.formatted(.number.precision(.fractionLength(0...1))) }
        if weights.count == 1, let weight = weights.first {
            return "\(w(weight))kg  " + sets.map { "\($0.reps)" }.joined(separator: " ")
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
    let onDelete: () -> Void
    @State private var memo = ""
    @FocusState private var editing: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let phrase = equalPhrase {
                Text(phrase).font(PGFont.title).lineLimit(2)
            }
            HStack(alignment: .firstTextBaseline) {
                PGNumber(value: session.volume.formatted(.number.precision(.fractionLength(0))), unit: "kg", size: 24)
                Spacer()
                MetaLine(["\(Set(session.sets.map(\.exerciseID)).count)종목", "\(session.sets.count)세트"])
            }
            if !records.isEmpty {
                FlowLayout(spacing: 6) {
                    ForEach(records) { r in
                        Text("PR \(store.exercise(id: r.exerciseID)?.displayName ?? r.exerciseID) \(r.current.kgText)")
                            .font(.system(size: 11, weight: .bold)).lineLimit(1)
                            .padding(.horizontal, 9).padding(.vertical, 4)
                            .foregroundStyle(theme.onAccent).background(theme.accentColor, in: Capsule())
                    }
                }
            }
            ForEach(WorkoutStore.groupedByExercise(session.sets), id: \.exerciseID) { group in
                HStack(alignment: .top) {
                    Text(store.exercise(id: group.exerciseID)?.displayName ?? group.exerciseID).font(.system(size: 14, weight: .bold))
                    Spacer()
                    Text(DayDetailSheet.summary(group.sets)).font(.system(size: 13)).monospacedDigit().muted()
                }
            }
            memoField
            HStack {
                Button(action: onShare) { Label("공유 카드", systemImage: "square.and.arrow.up").font(.system(size: 13, weight: .bold)) }
                Spacer()
                Button(role: .destructive, action: onDelete) { Text("기록 삭제").font(.system(size: 13, weight: .bold)) }
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("day.delete")
            }
        }
        .pgCard()
        .onAppear { memo = store.reviews[session.id]?.memo ?? "" }
        .onChange(of: editing) { _, isEditing in if !isEditing { store.setMemo(memo, for: session.id) } }
    }

    /// The session sticker's comparison: "북극곰 1마리만큼".
    private var equalPhrase: String? {
        let ids = store.reviews[session.id]?.stickerIDs ?? []
        guard let sticker = ids.compactMap({ StickerCatalog.byID[$0] }).first(where: { StickerBook.band(forTier: StickerBook.tier(forKg: $0.kg)) == .session })
        else { return nil }
        let count = max(1, Int(session.volume / sticker.kg))
        return "\(sticker.nameKo) \(count.formatted())\(sticker.counter)만큼"
    }

    private var records: [NewRecord] {
        PersonalRecordAnalyzer().newRecords(in: session, history: store.sessions)
            .filter { $0.kind == .e1RM || $0.kind == .heaviestWeight }
            .reduce(into: [NewRecord]()) { kept, r in if !kept.contains(where: { $0.exerciseID == r.exerciseID }) { kept.append(r) } }
    }

    private var memoField: some View {
        HStack(spacing: 8) {
            Image(systemName: "pencil").font(.system(size: 12, weight: .bold)).opacity(0.5)
            TextField("한 줄 메모", text: $memo)
                .font(.system(size: 14))
                .focused($editing)
                .submitLabel(.done)
                .onSubmit { editing = false }
                .accessibilityIdentifier("day.memo")
        }
        .padding(.top, 8)
        .overlay(alignment: .top) {
            Rectangle().fill(.primary.opacity(0.18)).frame(height: 1)
                .mask(HStack(spacing: 3) { ForEach(0..<60, id: \.self) { _ in Rectangle().frame(width: 3) } })
        }
    }
}
