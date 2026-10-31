import SwiftUI

/// After finishing a workout: check-in questions, then a sticker pack that opens into its stickers
/// on the same screen (lifetime milestones last), with the result one tap away.
struct PostWorkoutView: View {
    @Environment(\.theme) private var theme
    let completion: WorkoutCompletion
    let store: WorkoutStore

    private enum Stage: Equatable { case survey, pack, result }

    @State private var stage: Stage = .survey
    @State private var answers: [Int] = []
    private var openPack = false

    init(completion: WorkoutCompletion, store: WorkoutStore) {
        self.completion = completion
        self.store = store
        #if DEBUG
        switch ProcessInfo.processInfo.environment["PG_STAGE"] {
        case "pack": _stage = State(initialValue: .pack)
        case "reveal": _stage = State(initialValue: .pack); openPack = true
        case "result": _stage = State(initialValue: .result)
        default: break
        }
        #endif
    }

    /// All four check-in questions, so the suggestions and the readiness score rest on what the user
    /// actually said: how hard it was, how tired they were going in, how they felt, and last night's sleep.
    private var questions: [ConditionSurvey.Question] { ConditionSurvey.Question.allCases }

    /// Every sticker earned, in the order the pack shows them.
    private var awards: [StickerAward] { completion.allAwards }

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            switch stage {
            case .survey:
                SurveyPage(completion: completion, questions: questions, answered: answers.count,
                           onAnswer: answer, onSkip: skip)
                    .id(answers.count)
                    .transition(.push(from: .trailing))
            case .pack:
                StickerPackView(awards: awards, sessionKg: completion.session.volume, opened: openPack) { stage = .result }
                    .transition(.opacity)
            case .result:
                WorkoutResultView(completion: completion, report: store.report(for: completion.session.id), store: store)
                    .transition(.opacity)
            }
        }
        .foregroundStyle(theme.text)
        .animation(.snappy, value: stage)
        .animation(.snappy, value: answers.count)
    }

    private func answer(_ value: Int) {
        answers.append(value)
        guard answers.count == questions.count, let survey = ConditionSurvey(answers: answers) else { return }
        store.submitSurvey(survey, for: completion.session.id)
        afterSurvey()
    }

    private func skip() {
        store.submitSurvey(nil, for: completion.session.id)
        afterSurvey()
    }

    private func afterSurvey() { stage = awards.isEmpty ? .result : .pack }
}

extension WorkoutCompletion {
    /// Every sticker of the workout: session, heaviest set, week, then lifetime milestones.
    var allAwards: [StickerAward] { ([award, liftAward].compactMap { $0 }) + weeklyAwards + milestoneAwards }
}

private extension View {
    /// The soft tile the result screen's numbers and exercise tables sit on, the same on every theme.
    func resultTile() -> some View {
        padding(14).background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
    }
}

// MARK: - Survey

private struct SurveyPage: View {
    @Environment(\.theme) private var theme
    let completion: WorkoutCompletion
    let questions: [ConditionSurvey.Question]
    let answered: Int
    let onAnswer: (Int) -> Void
    let onSkip: () -> Void

    var body: some View {
        let question = questions[answered]
        VStack(spacing: 16) {
            HStack(spacing: 6) {
                ForEach(0..<questions.count, id: \.self) { i in
                    Capsule().fill(i < answered ? theme.bgBar : theme.text.opacity(0.2)).frame(height: 5)
                }
                Button("설문 건너뛰기", action: onSkip)
                    .font(.pg(size: 13, weight: .bold)).lineLimit(1).fixedSize().opacity(0.7).padding(.leading, 12)
            }
            .padding(.top, 8)
            // The silhouette takes whatever room the question leaves, so the question and its answers
            // stay together at the bottom within thumb reach on any screen height.
            mysterySticker
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            // Progress is shown by the bar at the top; the question stands alone.
            Text(question.title).font(PGFont.question).frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 4)
            VStack(spacing: 8) {
                ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                    Button { onAnswer(index + 1) } label: {
                        HStack(spacing: 12) {
                            Text(option).font(.pg(size: 16, weight: .bold))
                            Spacer()
                        }
                        .padding(.horizontal, 16).frame(height: 50)
                        .foregroundStyle(theme.cardText)
                        .background(theme.cardColor, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, PGMetric.screenPadding)
        .padding(.bottom, 20)
    }

    /// The sticker waiting behind the survey, shown only as a silhouette so the reveal still surprises.
    private var mysterySticker: some View {
        let awards = completion.allAwards
        return VStack(spacing: 10) {
            ZStack {
                Circle().fill(RadialGradient(colors: [theme.accentColor.opacity(0.35), .clear], center: .center, startRadius: 4, endRadius: 120))
                    .frame(width: 240, height: 240)
                if let first = awards.first {
                    Image(first.sticker.imageName).renderingMode(.template).resizable().scaledToFit()
                        .foregroundStyle(theme.cardText.opacity(0.9))
                        .frame(maxWidth: 240, maxHeight: 260)
                        .padding(.vertical, 20)
                        .rotationEffect(.degrees(-6))
                        .overlay(Text("?").font(PGFont.display(54)).foregroundStyle(theme.cardColor))
                } else {
                    Image("Brand/mm_victory").resizable().scaledToFit().frame(maxHeight: 260)
                        .padding(.vertical, 20)
                }
            }
            .frame(minHeight: 150, maxHeight: .infinity)
            .clipped()
            // The stickers are already earned; the survey only sharpens next time's suggestions.
            VStack(spacing: 3) {
                Text("오늘 운동 끝").font(.pg(size: 14, weight: .bold))
                Text("\(questions.count)가지만 답하면 다음 추천이 정확해져요").font(.pg(size: 12)).muted()
            }
            .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Sticker pack

/// A sealed foil pack holding every sticker of the workout. Tap or swipe across to tear the top
/// strip off; the stickers then come out on the same screen, one page each, with the result one
/// button away.
private struct StickerPackView: View {
    @Environment(\.theme) private var theme
    let awards: [StickerAward]
    let sessionKg: Double
    let onDone: () -> Void

    @State private var torn: Bool
    @State private var opened: Bool
    @State private var shine = false
    @State private var page = 0
    @State private var shownKg = 0.0
    /// Pages whose flip already played, so swiping back does not replay it.
    @State private var played: Set<Int> = []

    init(awards: [StickerAward], sessionKg: Double, opened: Bool = false, onDone: @escaping () -> Void) {
        self.awards = awards
        self.sessionKg = sessionKg
        self.onDone = onDone
        _torn = State(initialValue: opened)
        _opened = State(initialValue: opened)
    }

    private var hasLifetime: Bool { awards.contains { $0.band == .lifetime } }

    var body: some View {
        ZStack {
            RadialGradient(colors: [theme.accentColor.opacity(0.22), .clear], center: .init(x: 0.5, y: 0.45), startRadius: 10, endRadius: 360)
                .ignoresSafeArea()
            if opened { stickers.transition(.opacity) } else { sealed.transition(.opacity) }
        }
        .animation(.easeOut(duration: 0.25), value: opened)
    }

    private var sealed: some View {
        VStack(spacing: 22) {
            Text("오늘의 스티커 팩").font(PGFont.label).muted()
            pack
            VStack(spacing: 8) {
                Text("\(awards.count)장 들어 있어요").font(.pg(size: 18, weight: .bold))
                HStack(spacing: 6) {
                    ForEach(bands, id: \.self) { band in
                        Text(band.displayName).font(.pg(size: 11, weight: .bold))
                            .padding(.horizontal, 9).padding(.vertical, 4)
                            .background(.primary.opacity(0.1), in: Capsule())
                    }
                }
                // Right under the pack, where the eyes already are.
                Text(torn ? " " : "눌러서 뜯기").font(.pg(size: 12)).muted().padding(.top, 10)
            }
            Spacer()
        }
        .padding(.top, 90)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { tear() }
        .gesture(DragGesture(minimumDistance: 20).onEnded { if abs($0.translation.width) > 40 { tear() } })
        .sensoryFeedback(.impact(weight: .heavy), trigger: torn)
        .onAppear { withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) { shine = true } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("스티커 팩, \(awards.count)장")
        .accessibilityHint("두 번 눌러서 뜯기")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("pack")
    }

    /// The opened pack: the day's total once at the top, one sticker per page, the result below.
    private var stickers: some View {
        VStack(spacing: 6) {
            Text(Int(shownKg).formatted()).font(PGFont.display(46)).monospacedDigit()
                .contentTransition(.numericText(value: shownKg))
            Text("오늘 든 총 무게").font(PGFont.label).muted()
            TabView(selection: $page) {
                ForEach(Array(awards.enumerated()), id: \.offset) { index, award in
                    StickerRevealCard(award: award, alreadyPlayed: played.contains(index),
                                      onPlayed: { played.insert(index) },
                                      onTapDone: { advance(from: index) })
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(maxHeight: 400)
            if awards.count > 1 {
                HStack(spacing: 6) {
                    ForEach(awards.indices, id: \.self) { i in
                        Circle().fill(.primary.opacity(i == page ? 0.9 : 0.25)).frame(width: 6, height: 6)
                    }
                }
                .accessibilityHidden(true)
            }
            Spacer(minLength: 12)
            if awards.count > 1, page < awards.count - 1 {
                Text("옆으로 넘기면 다음 스티커").font(.pg(size: 12)).muted()
            }
            Button("결과 보기", action: onDone)
                .buttonStyle(PGButtonStyle())
                .accessibilityIdentifier("reveal.result")
                .padding(.horizontal, PGMetric.screenPadding)
                .padding(.bottom, 20)
        }
        .padding(.top, 50)
        .onAppear { withAnimation(.easeOut(duration: 0.6)) { shownKg = sessionKg } }
    }

    /// Where the stickers came from (운동 1회, 한 번에 든 무게, 주간 누적...), in reveal order.
    private var bands: [StickerBook.Band] {
        var seen = Set<StickerBook.Band>()
        return awards.map(\.band).filter { seen.insert($0).inserted }
    }

    private var pack: some View {
        let foil = LinearGradient(colors: hasLifetime ? [Color(hex: 0xC9A84C), Color(hex: 0xF3E3A6), Color(hex: 0xB08C3A)]
                                                      : [Color(hex: 0x9AA5B1), Color(hex: 0xDDE3E8), Color(hex: 0x8D99A6)],
                                  startPoint: .topLeading, endPoint: .bottomTrailing)
        return ZStack(alignment: .top) {
            // Body of the pack.
            RoundedRectangle(cornerRadius: 18, style: .continuous).fill(foil)
                .overlay {
                    LinearGradient(colors: [.clear, .white.opacity(0.7), .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 70).rotationEffect(.degrees(20))
                        .offset(x: shine ? 120 : -120)
                        .blendMode(.screen)
                }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay {
                    VStack(spacing: 8) {
                        if let first = awards.first {
                            Image(first.sticker.imageName).renderingMode(.template).resizable().scaledToFit()
                                .foregroundStyle(.black.opacity(0.55)).frame(width: 120, height: 96)
                                .overlay(Text("?").font(PGFont.display(40)).foregroundStyle(.white.opacity(0.85)))
                        }
                        Text("PokétGym").font(PGFont.script(22)).foregroundStyle(.black.opacity(0.7))
                        Text(hasLifetime ? "LEGENDARY" : "STICKERS").font(.pg(size: 10, weight: .black)).tracking(3)
                            .foregroundStyle(.black.opacity(0.55))
                    }
                    .padding(.top, 20)
                }
                .offset(y: torn ? 420 : 0)
                .opacity(torn ? 0 : 1)
            // Crimped top strip that tears away.
            ZStack {
                Rectangle().fill(foil)
                HStack(spacing: 4) { ForEach(0..<18, id: \.self) { _ in Capsule().fill(.black.opacity(0.12)).frame(width: 3, height: 14) } }
            }
            .frame(height: 30)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 18, topTrailingRadius: 18, style: .continuous))
            .overlay(alignment: .bottom) {
                DashedRule().stroke(.black.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [3, 3])).frame(height: 1)
            }
            .rotationEffect(.degrees(torn ? -24 : 0), anchor: .leading)
            .offset(x: torn ? 260 : 0, y: torn ? -160 : 0)
            .opacity(torn ? 0 : 1)
        }
        .frame(width: 200, height: 280)
        .shadow(color: .black.opacity(0.3), radius: 14, y: 8)
        .rotationEffect(.degrees(-3))
    }

    private func tear() {
        guard !torn else { return }
        withAnimation(.easeIn(duration: 0.45)) { torn = true }
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            opened = true
        }
    }

    /// Tapping a sticker that has finished turns to the next one; the last one leads to the result.
    private func advance(from index: Int) {
        if index + 1 < awards.count {
            withAnimation(.snappy) { page = index + 1 }
        } else {
            onDone()
        }
    }
}

// MARK: - Sticker reveal

/// One sticker coming out of the pack: a black silhouette pops, flips to color, then is named.
/// Tap to skip ahead; a finished card turns to the next one.
private struct StickerRevealCard: View {
    @Environment(\.theme) private var theme
    let award: StickerAward
    let alreadyPlayed: Bool
    let onPlayed: () -> Void
    let onTapDone: () -> Void

    @State private var popped = false
    @State private var frontAngle = 0.0
    @State private var backAngle = -90.0
    @State private var named = false
    @State private var finished = false

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                sticker.brightness(-1).opacity(0.92)
                    .rotation3DEffect(.degrees(frontAngle), axis: (0, 1, 0), perspective: 0.6)
                    .opacity(frontAngle >= 90 ? 0 : 1)
                sticker.shadow(color: .black.opacity(0.4), radius: 12, y: 6)
                    .rotation3DEffect(.degrees(backAngle), axis: (0, 1, 0), perspective: 0.6)
                    .opacity(backAngle <= -90 ? 0 : 1)
            }
            .frame(width: 230, height: 230)
            .scaleEffect(popped ? 1 : 0.6).opacity(popped ? 1 : 0)
            .padding(.top, 18)
            Text("NEW").font(PGFont.script(30)).foregroundStyle(theme.bgBar).opacity(named && award.isNew ? 1 : 0)
            Text(award.phrase).font(.pg(size: 18, weight: .bold)).opacity(named ? 1 : 0).offset(y: named ? 0 : 8)
            Text(award.band.displayName).font(.pg(size: 11, weight: .bold))
                .padding(.horizontal, 9).padding(.vertical, 4)
                .background(.primary.opacity(0.1), in: Capsule())
                .opacity(named ? 1 : 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .contentShape(Rectangle())
        .onTapGesture { finished ? onTapDone() : finish() }
        .task { await play() }
        .sensoryFeedback(.impact(weight: .heavy), trigger: popped)
        .sensoryFeedback(.success, trigger: backAngle)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(award.phrase), \(award.band.displayName)")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("reveal")
    }

    private var sticker: some View {
        Image(award.sticker.imageName).resizable().scaledToFit().rotationEffect(.degrees(-5))
    }

    private func play() async {
        guard !alreadyPlayed else { show(); return }
        try? await Task.sleep(for: .milliseconds(300))
        withAnimation(.spring(response: 0.45, dampingFraction: 0.6)) { popped = true }
        try? await Task.sleep(for: .milliseconds(500))
        guard !finished else { return }
        withAnimation(.easeIn(duration: 0.25)) { frontAngle = 90 }
        try? await Task.sleep(for: .milliseconds(250))
        withAnimation(.easeOut(duration: 0.3)) { backAngle = 0 }
        try? await Task.sleep(for: .milliseconds(400))
        guard !finished else { return }
        withAnimation(.easeOut(duration: 0.3)) { named = true }
        finished = true
        onPlayed()
    }

    private func finish() {
        withAnimation(.easeOut(duration: 0.2)) { show() }
        onPlayed()
    }

    private func show() {
        finished = true
        popped = true; frontAngle = 90; backAngle = 0; named = true
    }
}

// MARK: - Result

struct WorkoutResultView: View {
    @Environment(\.theme) private var theme
    @Environment(AppNavigator.self) private var navigator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let completion: WorkoutCompletion
    let report: WorkoutReport?
    let store: WorkoutStore
    @State private var showingShare = false
    /// Long-pressed sticker lifted off the page, and how far it has been dragged.
    @State private var lifted = false
    @State private var drag: CGSize = .zero
    @State private var flying = false
    @AppStorage("resultDetailsExpanded") private var detailsExpanded = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button { store.dismissCompletion() } label: {
                    // The only way out of the result, so it reads as a button, not a stray word.
                    Text("완료").font(.pg(size: 15, weight: .bold)).foregroundStyle(theme.text)
                        .padding(.horizontal, 18).frame(minHeight: 40)
                        .background(.primary.opacity(0.14), in: Capsule())
                        .frame(minHeight: 44)
                }
                .accessibilityIdentifier("result.done")
            }
            .padding(.horizontal, PGMetric.screenPadding)
            // The first screen holds the sticker, the numbers, the best record and the next step;
            // the rest waits behind one folded row.
            let advice = self.advice
            ScrollView {
                VStack(spacing: PGMetric.sectionGap) {
                    if let award = heroAward { hero(award) }
                    summaryCard(advice)
                    workoutLog
                    otherAwards
                    details(advice)
                    Text(EstimateDisclaimer.general).font(.pg(size: 11)).muted()
                }
                .padding(.horizontal, PGMetric.screenPadding)
                .padding(.top, 8).padding(.bottom, 20)
            }
            .scrollIndicators(.hidden)
            actions
        }
        .fullScreenCover(isPresented: $showingShare) {
            ShareStudioView(content: shareContent, store: store).environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
    }

    /// The sticker shown large: the session one, unless it is kept off shared cards (brand cars,
    /// nudity); then the first of the others that is not.
    private var heroAward: StickerAward? {
        guard let award = completion.award, !award.sticker.isShareable else { return completion.award }
        return completion.allAwards.first { $0.sticker.isShareable } ?? award
    }

    private var shareContent: ShareContent {
        let awards = completion.allAwards
        let record = completion.newRecords.first(where: { $0.kind == .e1RM }).map {
            "\(store.exercise(id: $0.exerciseID)?.displayName ?? $0.exerciseID) PR \($0.current.kgText)"
        }
        return ShareContent(session: completion.session, store: store, awards: awards, recordText: record)
    }

    /// The sticker is the hero: large and centered. Long-press lifts it;
    /// swipe up sticks it on today's calendar cell.
    private func hero(_ award: StickerAward) -> some View {
        VStack(spacing: 10) {
            ZStack {
                StickerImage(sticker: award.sticker, full: true).frame(width: 140, height: 112)
                    .rotationEffect(.degrees(lifted ? 2 : -5))
                    .scaleEffect(lifted ? 1.08 : 1)
                    .shadow(color: .black.opacity(lifted ? 0.45 : 0.35), radius: lifted ? 14 : 6, y: lifted ? 10 : 4)
                    .offset(drag)
                    .offset(y: flying ? -900 : 0)
                    .opacity(flying ? 0 : 1)
                    .gesture(stickGesture(award))
                    .sensoryFeedback(.impact(weight: .light), trigger: lifted) { _, new in new }
                    .accessibilityAction(named: "달력에 붙이기") { stick(award) }
            }
            .frame(height: 124)
            if award.isNew {
                Text("새 스티커").font(.pg(size: 11, weight: .black)).padding(.horizontal, 10).padding(.vertical, 4)
                    .foregroundStyle(theme.onAccent).background(theme.accentColor, in: Capsule())
            }
            Text("\(award.phrase)만큼 들었어요").font(.pg(size: 22, weight: .bold)).multilineTextAlignment(.center)
                .lineLimit(2).minimumScaleFactor(0.8)
                .accessibilityIdentifier("awardPhrase")
            MetaLine([completion.session.date.formatted(.ko.month().day().weekday(.wide))] + [completion.routineName].compactMap { $0 })
        }
        .frame(maxWidth: .infinity)
    }

    /// The two things to do with the result, pinned under the scroll. Sticking has a visible button
    /// for what was a hidden long-press; the gesture still works for those who find it.
    private var actions: some View {
        HStack(spacing: 10) {
            if let award = heroAward {
                Button { stick(award) } label: { Label("달력에 붙이기", systemImage: "calendar.badge.plus") }
                    .buttonStyle(PGButtonStyle(kind: .secondary))
                    .accessibilityIdentifier("result.stick")
            }
            // Named for what it makes, instead of a bare share icon in the corner.
            Button { showingShare = true } label: { Label("기록 카드 만들기", systemImage: "square.and.arrow.up") }
                .buttonStyle(PGButtonStyle())
                .accessibilityIdentifier("result.share")
        }
        .padding(.horizontal, PGMetric.screenPadding)
        .padding(.top, 10).padding(.bottom, 8)
        .background(theme.bg)
    }

    private func stickGesture(_ award: StickerAward) -> some Gesture {
        LongPressGesture(minimumDuration: 0.3)
            .sequenced(before: DragGesture())
            .onChanged { value in
                switch value {
                case .first(true): withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) { lifted = true }
                case .second(true, let d): drag = CGSize(width: (d?.translation.width ?? 0) * 0.3, height: min(d?.translation.height ?? 0, 30))
                default: break
                }
            }
            .onEnded { value in
                if case .second(true, let d) = value, (d?.translation.height ?? 0) < -80 {
                    stick(award)
                } else {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { lifted = false; drag = .zero }
                }
            }
    }

    /// Sends the sticker flying up, then closes the result and lands it on today's calendar cell.
    private func stick(_ award: StickerAward) {
        withAnimation(.easeIn(duration: reduceMotion ? 0.01 : 0.45)) { flying = true }
        Task {
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 50 : 450))
            navigator.tab = .home
            navigator.stuckSticker = award.sticker.id
            store.dismissCompletion()
        }
    }

    private var advice: [ProgressionSuggestion] {
        ProgressionAdvisor(exercises: ExerciseLibrary.byID)
            .suggestions(after: completion.session, sessions: store.sessions, reviews: store.reviews)
    }

    /// The best record of the day: an estimated 1RM before the other kinds.
    private var topRecord: NewRecord? {
        completion.newRecords.first { $0.kind == .e1RM } ?? completion.newRecords.first
    }

    /// Four numbers in a 2×2 grid (total weight, time or exercises, sets and reps, heaviest weight), then
    /// the best record and the first suggestion for next time, each on one line. Both lists are in full
    /// under the fold.
    private func summaryCard(_ advice: [ProgressionSuggestion]) -> some View {
        let session = completion.session
        let seconds = max(Int(session.sets.last?.date.timeIntervalSince(session.date) ?? 0), 0)
        let working = session.sets.filter { !$0.isWarmup }
        let top = working.map(\.weight).max() ?? 0
        return VStack(spacing: 8) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                metric("총 무게") { PGNumber(value: session.volume.weightNumber, unit: WeightUnit.current.symbol, size: 24) }
                metric("운동 시간") { durationText(seconds) }
                metric("세트 · 횟수") {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        PGNumber(value: "\(working.count)", unit: "세트", size: 24)
                        PGNumber(value: "\(working.reduce(0) { $0 + $1.reps })", unit: "회", size: 24)
                    }
                    .lineLimit(1).minimumScaleFactor(0.7)
                }
                metric("최고 무게") { PGNumber(value: top.weightNumber, unit: WeightUnit.current.symbol, size: 24) }
            }
            if topRecord != nil || !advice.isEmpty {
                VStack(spacing: 8) {
                    if let r = topRecord {
                        let more = completion.newRecords.count - 1
                        summaryRow("새 기록", "\(name(r.exerciseID)) \(r.kind.displayName) \(r.current.kgText)", more > 0 ? "외 \(more)" : nil)
                    }
                    if let a = advice.first { summaryRow("다음엔", "\(name(a.exerciseID)) \(Self.target(a))", nil) }
                }
                .resultTile()
            }
        }
    }

    /// Time from the workout's start to its last set: "1시간 5분", "38분", "45초"; a dash when nothing was timed.
    @ViewBuilder
    private func durationText(_ seconds: Int) -> some View {
        if seconds >= 3600 {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                PGNumber(value: "\(seconds / 3600)", unit: "시간", size: 24)
                PGNumber(value: "\(seconds / 60 % 60)", unit: "분", size: 24)
            }
            .lineLimit(1).minimumScaleFactor(0.7)
        } else if seconds >= 60 {
            PGNumber(value: "\(seconds / 60)", unit: "분", size: 24)
        } else if seconds > 0 {
            PGNumber(value: "\(seconds)", unit: "초", size: 24)
        } else {
            Text("-").font(PGFont.display(24)).muted()
        }
    }

    private func metric(_ title: String, @ViewBuilder value: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.pg(size: 12, weight: .bold)).muted()
            value()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .resultTile()
        .accessibilityElement(children: .combine)
    }

    private func summaryRow(_ title: String, _ value: String, _ extra: String?) -> some View {
        HStack(spacing: 8) {
            Text(title).font(.pg(size: 13, weight: .bold)).muted()
            Spacer(minLength: 8)
            Text(value).font(.pg(size: 14, weight: .bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.75)
            if let extra { Text(extra).font(.pg(size: 12)).muted() }
        }
        .accessibilityElement(children: .combine)
    }

    private func name(_ exerciseID: String) -> String { store.exercise(id: exerciseID)?.displayName ?? exerciseID }

    /// The suggestion as a bare target: "72.5kg", "70kg × 8회", "9회".
    static func target(_ a: ProgressionSuggestion) -> String {
        switch a.kind {
        case .increase: a.weight.kgText
        case .hold: "\(a.weight.kgText) × \(a.reps)회"
        case .moreReps: "\(a.reps)회"
        }
    }

    /// Week progress, muscles, every record and suggestion, and the condition analysis behind one row.
    /// The row's line says what is inside, so it can stay closed.
    @ViewBuilder
    private func details(_ advice: [ProgressionSuggestion]) -> some View {
        Button { withAnimation(.snappy) { detailsExpanded.toggle() } } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("오늘 운동 자세히").font(PGFont.section)
                    Text(detailsSummary).font(.pg(size: 12)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.8).muted()
                }
                Spacer(minLength: 6)
                Text(detailsExpanded ? "접기" : "펼치기").font(.pg(size: 12, weight: .semibold)).muted()
                Image(systemName: "chevron.down").font(.pg(size: 11, weight: .bold)).muted()
                    .rotationEffect(.degrees(detailsExpanded ? 180 : 0))
            }
            .pgCard(padding: 14)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("result.details")
        if detailsExpanded {
            nextStickerCard
            musclesCard
            records
            nextWorkout(advice)
            analysis
        }
    }

    /// "준비도 85  가슴 삼두  주간 스티커까지 1,200kg", leaving out what is missing.
    private var detailsSummary: String {
        var parts: [String] = []
        if let survey = report?.survey { parts.append("준비도 \(Int(survey.readiness.rounded()))") }
        let muscles = MuscleIntensity.levels(loads: MuscleLoadCalculator().load(for: [completion.session])).mainMuscles(2)
        if !muscles.isEmpty { parts.append(muscles.map(\.displayName).joined(separator: " ")) }
        if let next = store.stickerBook.nextTier(.weekly, after: completion.weekTotalKg) {
            parts.append("주간 스티커까지 \((next - completion.weekTotalKg).kgText)")
        }
        return parts.isEmpty ? "근육과 컨디션 분석" : parts.joined(separator: "  ")
    }

    /// What was actually lifted, one card per exercise: its sets as a table of weight, reps and volume,
    /// and how the exercise's volume compares with the last time it was done.
    @ViewBuilder
    private var workoutLog: some View {
        let session = completion.session
        let ids = session.sets.reduce(into: [String]()) { if !$0.contains($1.exerciseID) { $0.append($1.exerciseID) } }
        if !ids.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("운동 기록").font(PGFont.section).padding(.top, 4)
                ForEach(ids, id: \.self) { id in exerciseLog(id, sets: session.sets.filter { $0.exerciseID == id }) }
            }
            .accessibilityIdentifier("result.log")
        }
    }

    private func exerciseLog(_ id: String, sets: [WorkoutSet]) -> some View {
        let working = sets.filter { !$0.isWarmup }
        let volume = working.reduce(0) { $0 + $1.volume }
        let previous = store.sessions.first { $0.id != completion.session.id && $0.date < completion.session.date && $0.sets.contains { $0.exerciseID == id && !$0.isWarmup } }
        let previousVolume = previous?.sets.filter { $0.exerciseID == id && !$0.isWarmup }.reduce(0) { $0 + $1.volume }
        let isRecord = completion.newRecords.contains { $0.exerciseID == id }
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(name(id)).font(.pg(size: 15, weight: .bold)).lineLimit(1)
                if isRecord {
                    Text("새 기록").font(.pg(size: 11, weight: .black)).padding(.horizontal, 8).padding(.vertical, 2)
                        .foregroundStyle(theme.onAccent).background(theme.accentColor, in: Capsule())
                }
                Spacer(minLength: 6)
                if let previousVolume, previousVolume > 0, volume > 0 {
                    Text(Self.signedPercent((volume - previousVolume) / previousVolume))
                        .font(.pg(size: 13, weight: .bold)).monospacedDigit().foregroundStyle(theme.cardBar)
                        .accessibilityLabel("지난번 대비 \(Self.signedPercent((volume - previousVolume) / previousVolume))")
                }
            }
            Grid(alignment: .trailing, horizontalSpacing: 10, verticalSpacing: 0) {
                GridRow {
                    Text("세트").gridColumnAlignment(.leading)
                    Text(WeightUnit.current.symbol)
                    Text("회")
                    Text("볼륨")
                }
                .font(.pg(size: 11, weight: .bold)).muted()
                .padding(.bottom, 4)
                ForEach(Array(sets.enumerated()), id: \.element.id) { index, set in
                    Divider().overlay(.primary.opacity(0.1)).gridCellColumns(4)
                    GridRow {
                        Text(set.isWarmup ? "W" : "\(sets[..<index].filter { !$0.isWarmup }.count + 1)")
                            .font(.pg(size: 13, weight: .bold)).muted()
                        Text(set.weight.weightNumber)
                        Text("\(set.reps)")
                        Text((set.weight * Double(set.reps)).weightNumber).muted()
                    }
                    .font(.pg(size: 14, weight: .bold)).monospacedDigit()
                    .opacity(set.isWarmup ? 0.6 : 1)
                    .frame(minHeight: 34)
                }
            }
            HStack {
                Text("합계").font(.pg(size: 12, weight: .bold)).muted()
                Spacer()
                Text(volume.kgText).font(.pg(size: 14, weight: .black)).monospacedDigit()
            }
        }
        .resultTile()
        .accessibilityElement(children: .contain)
    }

    private var musclesCard: some View {
        let levels = MuscleIntensity.levels(loads: MuscleLoadCalculator().load(for: [completion.session]))
        return VStack(spacing: PGMetric.gap) {
            // Records have their own card below; this one is only about the muscles.
            Text("오늘 쓴 근육").font(PGFont.section).frame(maxWidth: .infinity, alignment: .leading)
            MuscleFigure(levels: levels, height: 150).frame(maxWidth: .infinity)
        }
        .pgCard()
    }

    /// The week's progress toward its next sticker, as a tube of water.
    @ViewBuilder
    private var nextStickerCard: some View {
        if let next = store.stickerBook.nextTier(.weekly, after: completion.weekTotalKg) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("이번 주 새 스티커까지").font(PGFont.section)
                    Spacer()
                    Text((next - completion.weekTotalKg).kgText).font(.pg(size: 13, weight: .black)).monospacedDigit()
                }
                WaveTube(fraction: completion.weekTotalKg / next, onCard: true)
            }
            .pgCard()
        }
    }

    /// The other stickers of the workout as one-line chips: the sticker, what it equals and which
    /// band it came from. They were each shown large in the pack already.
    @ViewBuilder
    private var otherAwards: some View {
        let others = completion.allAwards.filter { $0 != heroAward }
        if !others.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(others.enumerated()), id: \.offset) { _, award in
                        HStack(spacing: 8) {
                            StickerImage(sticker: award.sticker).frame(width: 40, height: 30)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(award.phrase).font(.pg(size: 12, weight: .bold)).lineLimit(1)
                                Text(award.band.displayName).font(.pg(size: 10, weight: .semibold)).muted()
                            }
                        }
                        .padding(.horizontal, 10).padding(.vertical, 8)
                        .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .accessibilityLabel("함께 받은 스티커")
        }
    }

    /// Every record of the workout in one card.
    @ViewBuilder
    private var records: some View {
        if !completion.newRecords.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("새 기록 \(completion.newRecords.count)개").font(PGFont.section)
                ForEach(completion.newRecords) { r in
                    HStack {
                        Text("\(store.exercise(id: r.exerciseID)?.displayName ?? r.exerciseID)  \(r.kind.displayName)")
                            .font(.pg(size: 14)).lineLimit(1)
                        Spacer()
                        Text(r.current.kgText).font(.pg(size: 14, weight: .bold)).monospacedDigit()
                    }
                }
            }
            .pgCard()
        }
    }

    /// What to try next time per exercise, from today's sets and the effort answer.
    @ViewBuilder
    private func nextWorkout(_ advice: [ProgressionSuggestion]) -> some View {
        if !advice.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text("다음 운동 제안").font(PGFont.section).padding(.bottom, 6)
                ForEach(Array(advice.enumerated()), id: \.element.id) { index, a in
                    if index > 0 { Divider().overlay(.primary.opacity(0.12)) }
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: a.kind == .hold ? "equal" : "arrow.up.right").font(.pg(size: 11, weight: .black))
                            .frame(width: 22, height: 22)
                            .foregroundStyle(theme.onAccent).background(theme.accentColor, in: Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.exercise(id: a.exerciseID)?.displayName ?? a.exerciseID).font(.pg(size: 13)).lineLimit(1).muted()
                            Text(a.headline).font(.pg(size: 15, weight: .bold))
                            Text(a.reason).font(.pg(size: 11)).muted()
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 8)
                    .accessibilityElement(children: .combine)
                }
            }
            .pgCard()
            .accessibilityIdentifier("result.nextWorkout")
        }
    }

    @ViewBuilder
    private var analysis: some View {
        if let report {
            VStack(alignment: .leading, spacing: 10) {
                if let survey = report.survey {
                    HStack(alignment: .firstTextBaseline) {
                        PGNumber(value: "\(Int(survey.readiness.rounded()))", unit: "/ 100", size: 30)
                        Text("준비도").font(PGFont.label).muted()
                    }
                } else {
                    Text("설문을 건너뛰어 컨디션 분석은 없어요").font(.pg(size: 13)).muted()
                }
                if let s = report.performance.strengthChange { change("평소 대비 근력", s) }
                if let v = report.performance.volumeChange { change("평소 대비 볼륨", v) }
                ForEach(report.insights) { insight in
                    Text(insight.text).font(.pg(size: 14, weight: insight.tone == .caution ? .bold : .regular))
                }
            }
            .pgCard()
        }
    }

    private func change(_ title: String, _ value: Double) -> some View {
        HStack {
            Text(title).font(.pg(size: 14))
            Spacer()
            Text(Self.signedPercent(value)).font(.pg(size: 14, weight: .bold)).monospacedDigit()
        }
    }

    static func signedPercent(_ fraction: Double) -> String {
        // Anything that rounds to 0.0% shows without a sign instead of "-0.0%".
        guard abs(fraction) >= 0.0005 else { return ConditionAnalyzer.percent(0) }
        return (fraction >= 0 ? "+" : "-") + ConditionAnalyzer.percent(abs(fraction))
    }
}
