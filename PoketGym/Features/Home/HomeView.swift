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

/// Sessions and stickers of one calendar day.
struct DayDetailSheet: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    let day: Date
    @State private var sharing: WorkoutSession?

    var body: some View {
        let sessions = store.sessions(on: day)
        let stickers = store.stickers(on: day)
        ZStack {
            theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: PGMetric.gap) {
                    Text(day.formatted(.ko.month().day().weekday(.wide))).font(PGFont.question)
                    if !stickers.isEmpty {
                        HStack(spacing: 4) {
                            ForEach(Array(stickers.enumerated()), id: \.element.id) { index, sticker in
                                Image(sticker.imageName).resizable().scaledToFit().frame(height: 84)
                                    .rotationEffect(.degrees(Double(index * 11 % 17) - 8))
                                    .shadow(color: .black.opacity(0.4), radius: 3, y: 2)
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    if sessions.isEmpty {
                        Text("기록이 없어요").muted().frame(maxWidth: .infinity).padding(.top, 24)
                    }
                    ForEach(sessions) { session in
                        sessionCard(session)
                    }
                }
                .padding(PGMetric.screenPadding)
                .foregroundStyle(theme.text)
            }
        }
        .fullScreenCover(item: $sharing) { session in
            ShareStudioView(content: ShareContent(session: session, store: store), store: store)
                .environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func sessionCard(_ session: WorkoutSession) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                PGNumber(value: session.volume.formatted(.number.precision(.fractionLength(0))), unit: "kg", size: 24)
                Spacer()
                MetaLine(["\(session.sets.count)세트"])
            }
            ForEach(WorkoutStore.groupedByExercise(session.sets), id: \.exerciseID) { group in
                HStack(alignment: .top) {
                    Text(store.exercise(id: group.exerciseID)?.displayName ?? group.exerciseID).font(.system(size: 14, weight: .bold))
                    Spacer()
                    Text(Self.summary(group.sets)).font(.system(size: 13)).monospacedDigit().muted()
                }
            }
            HStack {
                Button { sharing = session } label: { Label("공유 카드", systemImage: "square.and.arrow.up").font(.system(size: 13, weight: .bold)) }
                Spacer()
                Button(role: .destructive) { store.deleteSession(id: session.id) } label: {
                    Text("기록 삭제").font(.system(size: 13, weight: .bold))
                }
                .foregroundStyle(.red)
            }
        }
        .pgCard()
    }

    /// "105kg x 5, 5, 5" when every set shares a weight, otherwise each set in turn.
    static func summary(_ sets: [WorkoutSet]) -> String {
        let weights = Set(sets.map(\.weight))
        let w = { (v: Double) in v.formatted(.number.precision(.fractionLength(0...1))) }
        if weights.count == 1, let weight = weights.first {
            return "\(w(weight))kg  " + sets.map { "\($0.reps)" }.joined(separator: " ")
        }
        return sets.map { "\(w($0.weight))x\($0.reps)" }.joined(separator: "  ")
    }
}
