import SwiftUI
import UserNotifications

/// When the first-run pages are shown: on a real install with nothing logged yet, once.
@MainActor
enum Onboarding {
    static let doneKey = "onboardingDone"

    static func shouldShow(store: WorkoutStore, defaults: UserDefaults = .standard) -> Bool {
        #if DEBUG
        let env = ProcessInfo.processInfo.environment
        if env["PG_ONBOARDING"] == "1" { return true }
        if env["PG_DEMO"] != nil || env["PG_SKIP_ONBOARDING"] != nil { return false }
        #endif
        guard !defaults.bool(forKey: doneKey) else { return false }
        // Someone updating from a build without these pages already knows the app.
        if !store.sessions.isEmpty {
            defaults.set(true, forKey: doneKey)
            return false
        }
        return true
    }
}

/// First launch. Three pages on what the app gives back (stickers, the recovery map, a summary with
/// restoring a backup), then goal, experience, body, days and place, the recommended program, and
/// Health and reminders. "건너뛰기" skips only the intro; "나중에" ends the setup on any page, keeping
/// what was typed and the starter routines.
struct OnboardingView: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(ProfileStore.self) private var profile
    let store: WorkoutStore
    let onDone: () -> Void

    enum Step: Int, CaseIterable {
        case stickers, recovery, features, goal, experience, body, schedule, result, connect

        var isIntro: Bool { rawValue < Step.goal.rawValue }
        static let setup: [Step] = [.goal, .experience, .body, .schedule, .result, .connect]
    }

    enum Field: Hashable, CaseIterable { case height, weight, age, bodyFat, muscle }
    enum Sex: Hashable { case female, male, unstated }
    enum ConnectState { case idle, working, done }

    @State private var step = Step.stickers
    @State private var goals: [ProgramAnswers.Goal] = []
    @State private var experience: ProgramAnswers.Experience?
    @State private var days: Set<Int> = [2, 4, 6]
    @State private var place = ProgramAnswers.Place.gym
    @State private var sex: Sex?
    @State private var heightText = ""
    @State private var weightText = ""
    @State private var ageText = ""
    @State private var bodyFatText = ""
    @State private var muscleText = ""
    @State private var touched: Set<Field> = []
    @State private var showComposition = false
    @AppStorage(WeightUnit.storageKey) private var unitRaw = WeightUnit.kg.rawValue
    @State private var plan: ProgramPlan?
    @State private var planAccepted = false
    @State private var shownDay = 0
    @State private var healthState: ConnectState = .idle
    @State private var remindersOn = false
    @State private var reminderTime = Calendar.current.date(bySettingHour: 19, minute: 0, second: 0, of: .now) ?? .now
    @State private var importing = false
    @State private var restoreResult: (message: String, restored: Bool)?
    @FocusState private var focus: Field?

    private var unit: WeightUnit { WeightUnit(rawValue: unitRaw) ?? .kg }

    var body: some View {
        NavigationStack {
            ZStack {
                theme.bg.ignoresSafeArea()
                VStack(spacing: 0) {
                    topBar
                    ScrollView {
                        page
                            .padding(.horizontal, PGMetric.screenPadding)
                            .padding(.top, 8).padding(.bottom, 24)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .id(step)
                            .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .scrollBounceBehavior(.basedOnSize)
                    footer
                }
                .foregroundStyle(theme.text)
            }
            .toolbar(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(nextField == nil ? "완료" : "다음") { focus = nextField }.font(.pg(size: 15, weight: .bold))
                }
            }
        }
        .animation(reduceMotion ? nil : .snappy, value: step)
        .onChange(of: focus) { old, _ in if let old { touched.insert(old) } }
        .onChange(of: step) { _, new in
            if new == .result { plan = ProgramRecommender.plan(for: answers); shownDay = 0 }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            restoreResult = BackupImport.restore(result, store: store, profile: profile)
        }
        .alert(restoreResult?.restored == true ? "기록을 가져왔어요" : "가져오지 못했어요",
               isPresented: Binding(get: { restoreResult != nil }, set: { if !$0 { closeRestore() } })) {
            Button("확인") { closeRestore() }
        } message: {
            Text(restoreResult?.message ?? "")
        }
        .onAppear {
            #if DEBUG
            // Design review: PG_ONBOARDING_STEP=7 opens on that page, PG_ONBOARDING_SAMPLE=1 fills example answers.
            let env = ProcessInfo.processInfo.environment
            if env["PG_ONBOARDING_SAMPLE"] == "1" {
                goals = [.muscle]; experience = .regular; sex = .male
                heightText = "172"; weightText = "70"; ageText = "28"
            }
            if let raw = env["PG_ONBOARDING_STEP"].flatMap(Int.init), let s = Step(rawValue: raw) {
                if s == .result { plan = ProgramRecommender.plan(for: answers) }
                step = s
            }
            #endif
        }
    }

    // MARK: Bars

    @ViewBuilder private var topBar: some View {
        if step.isIntro {
            HStack(spacing: 6) {
                Image("Brand/logo").resizable().scaledToFit().frame(width: 24, height: 24).blendMode(.screen)
                Text(AppInfo.displayName).font(PGFont.script(22))
            }
            .frame(maxWidth: .infinity).frame(height: 52)
            .accessibilityElement(children: .combine)
        } else {
            let index = Step.setup.firstIndex(of: step) ?? 0
            HStack(spacing: 0) {
                Button { go(Step(rawValue: step.rawValue - 1) ?? .features) } label: { PGIconButtonLabel(systemName: "chevron.left") }
                    .buttonStyle(.plain)
                    .accessibilityLabel("뒤로")
                Spacer()
                HStack(spacing: 6) {
                    ForEach(Step.setup.indices, id: \.self) { i in
                        Capsule().fill(i <= index ? theme.text : theme.text.opacity(0.18))
                            .frame(width: i == index ? 22 : 8, height: 6)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(Step.setup.count)단계 중 \(index + 1)단계")
                Spacer()
                Button("나중에") { finish() }
                    .font(.pg(size: 14, weight: .semibold)).muted()
                    .frame(minWidth: 40, alignment: .trailing)
                    .accessibilityIdentifier("onboarding.later")
            }
            .padding(.horizontal, PGMetric.screenPadding).frame(height: 56)
        }
    }

    private var footer: some View {
        VStack(spacing: 4) {
            Button(primaryTitle) { primary() }
                .buttonStyle(PGButtonStyle(height: 56))
                .disabled(!canContinue)
                .opacity(canContinue ? 1 : 0.35)
                .accessibilityIdentifier("onboarding.next")
            switch step {
            case .stickers, .recovery:
                textButton("건너뛰기") { go(.goal) }.accessibilityIdentifier("onboarding.skipIntro")
            case .features:
                Button("기록이 있어요 · 백업에서 복원") { importing = true }
                    .buttonStyle(PGButtonStyle(kind: .secondary, height: 50))
                    .padding(.top, 6)
                    .accessibilityIdentifier("onboarding.restore")
            case .result:
                textButton("다시 고르기") { go(.goal) }
            default:
                EmptyView()
            }
        }
        .padding(.horizontal, PGMetric.screenPadding).padding(.top, 8).padding(.bottom, 12)
    }

    private var primaryTitle: String {
        switch step {
        case .stickers, .recovery: "계속"
        case .features: "내 루틴 만들기"
        case .result: "이대로 시작"
        case .connect: "시작하기"
        default: "다음"
        }
    }

    private var canContinue: Bool {
        switch step {
        case .goal: !goals.isEmpty
        case .experience: experience != nil
        case .body: [Field.height, .weight, .age].allSatisfy { valid($0) == true }
            && (!showComposition || [Field.bodyFat, .muscle].allSatisfy { valid($0) != false })
        case .schedule: days.count >= 2
        default: true
        }
    }

    private func primary() {
        focus = nil
        switch step {
        case .result:
            planAccepted = true
            go(.connect)
        case .connect:
            finish()
        default:
            go(Step(rawValue: step.rawValue + 1) ?? .connect)
        }
    }

    private func go(_ next: Step) {
        focus = nil
        step = next
    }

    // MARK: Pages

    @ViewBuilder private var page: some View {
        switch step {
        case .stickers: stickersPage
        case .recovery: recoveryPage
        case .features: featuresPage
        case .goal: goalPage
        case .experience: experiencePage
        case .body: bodyPage
        case .schedule: schedulePage
        case .result: resultPage
        case .connect: connectPage
        }
    }

    private var stickersPage: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                sticker("rhino").frame(width: 118).rotationEffect(.degrees(-13)).offset(x: -108, y: -46)
                sticker("grizzly").frame(width: 104).rotationEffect(.degrees(11)).offset(x: 108, y: -26)
                sticker("african_elephant").frame(width: 188).shadow(color: .black.opacity(0.5), radius: 12, y: 8)
                Text("6,000 kg").font(PGFont.display(22))
                    .padding(.horizontal, 18).padding(.vertical, 6)
                    .foregroundStyle(theme.onAccent).background(theme.accentColor, in: Capsule())
                    .offset(y: 118)
            }
            .frame(maxWidth: .infinity).frame(height: 300)
            .accessibilityHidden(true)
            dots(0)
            heading("든 무게가\n스티커가 돼요", "운동을 마치면 든 무게만큼 스티커를 받아요.\n6,000kg이면 아프리카코끼리 1마리만큼이에요.")
        }
    }

    private var recoveryPage: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: 10) {
                Text("예상 회복도").font(.pg(size: 12)).muted()
                MuscleFigure(levels: Self.sampleRecovery.mapValues(\.mapIntensity), height: 230,
                             colors: Self.sampleRecovery.mapValues { Color(hex: $0.hex) })
                HStack(spacing: 14) {
                    ForEach([RecoveryStatus.fatigued, .recovering, .recovered], id: \.self) { status in
                        HStack(spacing: 5) {
                            Circle().fill(Color(hex: status.hex)).frame(width: 9, height: 9)
                            Text(status.displayName).font(.pg(size: 12)).muted()
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity).frame(minHeight: 300)
            dots(1)
            heading("근육 회복이\n눈에 보여요", "어느 근육이 지쳤고 어디가 회복됐는지\n몸 지도 한 장으로 알려 드려요.")
        }
    }

    private var featuresPage: some View {
        VStack(alignment: .leading, spacing: 0) {
            dots(2).padding(.top, 12)
            heading("\(AppInfo.displayName)으로\n할 수 있는 것", "몇 가지만 답하면 내 루틴이 만들어져요.")
            VStack(spacing: 0) {
                feature(title: "스티커 보상", detail: "든 무게만큼 동물과 탈것 스티커 \(StickerCatalog.all.count)종을 모아요") {
                    sticker("african_elephant")
                }
                Divider().overlay(.primary.opacity(0.08))
                feature(title: "근육 회복 지도", detail: "지친 근육과 회복된 근육을 한눈에 봐요") {
                    MuscleFigure(levels: Self.sampleRecovery.mapValues(\.mapIntensity), sides: [.front], height: 62,
                                 colors: Self.sampleRecovery.mapValues { Color(hex: $0.hex) })
                }
                Divider().overlay(.primary.opacity(0.08))
                feature(title: "내 수준 등급", detail: "체중 대비 힘과 체성분으로 단계를 매겨요") {
                    Image(PhysicalGrade.gold.imageName).resizable().scaledToFit()
                }
            }
            .pgCard(padding: 14)
            .padding(.top, 20)
        }
    }

    private var goalPage: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading("무엇을 위해\n운동하세요?", "두 개까지 고를 수 있어요.")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(ProgramAnswers.Goal.allCases, id: \.self) { goal in
                    let on = goals.contains(goal)
                    Button { toggle(goal) } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(alignment: .top) {
                                Text(goal.title).font(PGFont.bodyBold)
                                Spacer(minLength: 4)
                                if on { Image(systemName: "checkmark.circle.fill").font(.pg(size: 18)) }
                            }
                            Text(goal.detail).font(.pg(size: 12)).muted().fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, minHeight: 64, alignment: .topLeading)
                        .padding(14)
                        .background(.primary.opacity(on ? 0.14 : 0.06), in: RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .accessibilityIdentifier("onboarding.goal.\(goal.rawValue)")
                }
            }
            optionRow(title: "아직 잘 모르겠어요", detail: "건강 관리로 시작하고 나중에 바꿔요", selected: nil) {
                goals = [.health]
                go(.experience)
            }
        }
    }

    private var experiencePage: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading("웨이트는 얼마나\n해 보셨어요?", "분할 방식과 시작 무게를 정할 때 써요.")
            HStack(spacing: 12) {
                ForEach([1, 3, 5], id: \.self) { level in
                    let lit = experience.map { level <= [1, 3, 5][$0.rawValue] } ?? false
                    Image("Plates/strength_level\(level)").resizable().scaledToFit().frame(width: 76)
                        .saturation(lit ? 1 : 0).opacity(lit ? 1 : 0.35)
                }
            }
            .frame(maxWidth: .infinity).padding(.vertical, 8)
            .accessibilityHidden(true)
            ForEach(ProgramAnswers.Experience.allCases, id: \.self) { level in
                optionRow(title: level.title, detail: level.detail, selected: experience == level) { experience = level }
                    .accessibilityIdentifier("onboarding.exp.\(level.rawValue)")
            }
        }
    }

    private var bodyPage: some View {
        VStack(alignment: .leading, spacing: 14) {
            heading("몸 정보를\n알려 주세요", "시작 무게와 근력 등급 계산에만 써요.\n마이 탭 프로필에서 언제든 바꿀 수 있어요.")
            HStack(spacing: 16) {
                Image("Brand/mm_apose").resizable().scaledToFit().frame(height: 96).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    PGNumber(value: valid(.height) == true ? heightText : "—", unit: "cm", size: 24)
                    PGNumber(value: valid(.weight) == true ? weightText : "—", unit: unit.symbol, size: 24)
                }
                Spacer(minLength: 0)
            }
            .pgCard(padding: 12)
            VStack(alignment: .leading, spacing: 8) {
                Text("성별").font(PGFont.section)
                HStack(spacing: 8) {
                    choice("여자", selected: sex == .female) { sex = .female }
                    choice("남자", selected: sex == .male) { sex = .male }
                    choice("밝히지 않음", selected: sex == .unstated) { sex = .unstated }
                }
                Text("근력 등급 기준이 성별마다 달라요. 밝히지 않으면 등급은 체성분을 넣을 때 계산해요.")
                    .font(.pg(size: 12)).muted().fixedSize(horizontal: false, vertical: true)
            }
            VStack(spacing: 0) {
                numberField("키", .height, text: $heightText, placeholder: "172") { unitLabel("cm") }
                Divider().overlay(.primary.opacity(0.08))
                numberField("체중", .weight, text: $weightText, placeholder: unit == .kg ? "70" : "154") { unitSwitch }
                Divider().overlay(.primary.opacity(0.08))
                numberField("만 나이", .age, text: $ageText, placeholder: "28") { unitLabel("세") }
            }
            .pgCard(padding: 14)
            optionRow(title: "체성분도 알고 있어요", detail: "체지방률을 넣으면 피지컬 등급이 바로 나와요", selected: nil, trailing: showComposition ? "minus" : "plus") {
                showComposition.toggle()
            }
            .accessibilityValue(showComposition ? "펼침" : "접힘")
            if showComposition {
                VStack(spacing: 0) {
                    numberField("체지방률", .bodyFat, text: $bodyFatText, placeholder: "18") { unitLabel("%") }
                    Divider().overlay(.primary.opacity(0.08))
                    numberField("골격근량", .muscle, text: $muscleText, placeholder: unit == .kg ? "32" : "70") { unitLabel(unit.symbol) }
                }
                .pgCard(padding: 14)
                Text(sex == .male || sex == .female ? "결과지 스캔과 건강 앱 가져오기는 마이 탭 피지컬에서 할 수 있어요."
                                                    : "피지컬 등급은 성별 기준이 있어 성별을 고르면 저장돼요.")
                    .font(.pg(size: 12)).muted().fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var schedulePage: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading("언제\n운동하세요?", "두 요일 이상 골라 주세요.\n루틴 탭의 주간 계획에 그대로 들어가요.")
            HStack(spacing: 6) {
                ForEach(Self.weekdays.indices, id: \.self) { i in
                    let entry = Self.weekdays[i]
                    let on = days.contains(entry.day)
                    Button {
                        if on { days.remove(entry.day) } else { days.insert(entry.day) }
                    } label: {
                        Text(entry.name).font(.pg(size: 14, weight: .bold))
                            .frame(maxWidth: .infinity).frame(height: 44)
                            .foregroundStyle(on ? theme.onAccent : theme.text)
                            .background(on ? AnyShapeStyle(theme.accentColor) : AnyShapeStyle(Color.primary.opacity(0.08)), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(entry.name)요일")
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .accessibilityIdentifier("onboarding.day.\(entry.day)")
                }
            }
            Text(days.count >= 6 && experience == .new ? "주 \(days.count)일 · 처음이라면 주 4일까지를 권해요" : "주 \(days.count)일")
                .font(.pg(size: 13)).muted()
            Text("어디서 운동하세요?").font(PGFont.section).padding(.top, 12)
            ForEach(ProgramAnswers.Place.allCases, id: \.self) { option in
                optionRow(title: option.title, detail: option.detail, selected: place == option) { place = option }
                    .accessibilityIdentifier("onboarding.place.\(option.rawValue)")
            }
        }
    }

    @ViewBuilder private var resultPage: some View {
        if let plan {
            let list = plan.days
            let index = min(shownDay, max(list.count - 1, 0))
            VStack(alignment: .leading, spacing: 14) {
                heading("루틴이\n준비됐어요", "\(plan.name) · 주 \(list.count)일 · \(plan.scheme)")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(list.indices, id: \.self) { i in
                            let on = i == index
                            Button { shownDay = i } label: {
                                HStack(spacing: 4) {
                                    Text(Self.dayName(list[i].weekday)).font(.pg(size: 13, weight: .bold))
                                    Text(list[i].routine.name).font(.pg(size: 12)).opacity(0.7)
                                }
                                .padding(.horizontal, 14).frame(height: 36)
                                .foregroundStyle(on ? theme.onAccent : theme.text)
                                .background(on ? AnyShapeStyle(theme.accentColor) : AnyShapeStyle(Color.primary.opacity(0.08)), in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                }
                if list.indices.contains(index) {
                    let routine = list[index].routine
                    let levels = muscleLevels(routine)
                    VStack(spacing: 10) {
                        MuscleFigure(levels: levels, height: 150).frame(maxWidth: .infinity)
                        MuscleChips(muscles: levels.filter { $0.value >= .moderate }.sorted { $0.value > $1.value }.map(\.key))
                    }
                    .pgCard()
                    VStack(spacing: 0) {
                        ForEach(routine.items) { item in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text(store.exercise(id: item.exerciseID)?.displayName ?? item.exerciseID)
                                    .font(.pg(size: 14)).fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 8)
                                VStack(alignment: .trailing, spacing: 1) {
                                    if let kg = item.weightKg { PGNumber(value: unit.number(kg), unit: unit.symbol, size: 18) }
                                    Text("\(item.sets)세트 × \(item.reps)회").font(.pg(size: 12)).muted()
                                }
                            }
                            .padding(.vertical, 9)
                            .accessibilityElement(children: .combine)
                            if item.id != routine.items.last?.id { Divider().overlay(.primary.opacity(0.08)) }
                        }
                    }
                    .pgCard(padding: 14)
                }
                firstStickerCard
                Text("시작 무게는 추정치이며 의학적 조언이 아니에요. 첫 운동을 기록하면 다음 무게를 다시 맞춰 드려요.")
                    .font(.pg(size: 12)).muted().fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var firstStickerCard: some View {
        let lightest = StickerCatalog.all.min { $0.kg < $1.kg }
        return HStack(spacing: 14) {
            Image("Brand/logo").resizable().scaledToFit().frame(width: 52, height: 52).blendMode(.screen).opacity(0.35)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("첫 운동을 마치면 첫 스티커를 받아요").font(.pg(size: 14, weight: .bold))
                if let lightest {
                    Text("가장 가벼운 \(lightest.nameKo)(\(lightest.kg.formatted())kg)부터 \(StickerCatalog.all.count)종")
                        .font(.pg(size: 12)).muted()
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if let lightest { StickerImage(sticker: lightest, locked: true).frame(width: 44, height: 44).accessibilityHidden(true) }
        }
        .pgCard(padding: 14)
        .accessibilityElement(children: .combine)
    }

    private var connectPage: some View {
        VStack(alignment: .leading, spacing: 20) {
            heading("거의 다 됐어요", "둘 다 선택이에요. 설정에서 언제든 켜고 끌 수 있어요.")
            VStack(alignment: .leading, spacing: 12) {
                Label("애플워치와 건강 앱", systemImage: "applewatch").font(PGFont.title)
                Text("수면, 안정 심박, 심박 변이도로 오늘 무게를 올려도 될지 알려 드려요. 읽기만 하고, 기기 밖으로 보내지 않아요.")
                    .font(PGFont.caption).muted()
                if HealthMetricsReader.isAvailable {
                    Button {
                        healthState = .working
                        Task { await store.loadHealth(); healthState = .done }
                    } label: {
                        Label(healthState == .done ? "연결했어요" : healthState == .working ? "연결하는 중" : "건강 앱 연결",
                              systemImage: healthState == .done ? "checkmark" : "heart.fill")
                    }
                    .buttonStyle(PGButtonStyle(kind: .secondary))
                    .disabled(healthState != .idle)
                    .accessibilityIdentifier("onboarding.health")
                } else {
                    Text("이 기기에서는 건강 앱을 쓸 수 없어요").font(.pg(size: 13, weight: .bold)).muted()
                }
            }
            .pgCard()
            VStack(alignment: .leading, spacing: 12) {
                Toggle(isOn: $remindersOn) { Label("운동 알림", systemImage: "bell.fill").font(PGFont.title) }
                    .accessibilityIdentifier("onboarding.reminder")
                Text("계획한 날 정한 시간에 알려 드려요. 그날 운동을 마쳤으면 보내지 않아요.").font(PGFont.caption).muted()
                if remindersOn {
                    DatePicker("시간", selection: $reminderTime, displayedComponents: .hourAndMinute).font(.pg(size: 15))
                }
            }
            .pgCard()
        }
    }

    // MARK: Pieces

    private func heading(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.pg(size: 26, weight: .bold)).fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(detail).font(PGFont.body).muted().fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 8)
    }

    private func dots(_ index: Int) -> some View {
        HStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { i in
                Capsule().fill(i == index ? theme.text : theme.text.opacity(0.18)).frame(width: i == index ? 22 : 8, height: 6)
            }
        }
        .padding(.bottom, 8)
        .accessibilityHidden(true)
    }

    private func sticker(_ id: String) -> some View {
        StickerArt.image("Stickers/\(id)").resizable().scaledToFit()
    }

    private func feature(title: String, detail: String, @ViewBuilder thumb: () -> some View) -> some View {
        HStack(spacing: 14) {
            thumb().frame(width: 56, height: 64).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(PGFont.bodyBold)
                Text(detail).font(.pg(size: 13)).muted().fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }

    private func textButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.pg(size: 14, weight: .semibold)).muted()
            .frame(minHeight: 44)
    }

    /// A tappable row; `selected` nil means it acts instead of choosing (no check circle).
    private func optionRow(title: String, detail: String, selected: Bool?, trailing: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(PGFont.bodyBold)
                    Text(detail).font(.pg(size: 12)).muted().fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                if let selected {
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle").font(.pg(size: 22))
                        .foregroundStyle(selected ? theme.text : theme.text.opacity(0.3))
                } else if let trailing {
                    Image(systemName: trailing).font(.pg(size: 16, weight: .bold)).muted()
                }
            }
            .padding(14)
            .background(.primary.opacity(selected == true ? 0.14 : 0.06), in: RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected == true ? .isSelected : [])
    }

    private func choice(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.pg(size: 15, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity).frame(height: 46)
                .foregroundStyle(selected ? theme.onAccent : theme.text)
                .background(selected ? AnyShapeStyle(theme.accentColor) : AnyShapeStyle(Color.primary.opacity(0.08)), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func numberField(_ label: String, _ field: Field, text: Binding<String>, placeholder: String,
                             @ViewBuilder trailing: () -> some View) -> some View {
        let message = error(field)
        let decimals = field == .weight || field == .bodyFat || field == .muscle
        return VStack(alignment: .trailing, spacing: 6) {
            HStack(spacing: 10) {
                Text(label).font(PGFont.bodyBold).frame(maxWidth: .infinity, alignment: .leading)
                TextField(placeholder, text: text)
                    .keyboardType(decimals ? .decimalPad : .numberPad)
                    .font(PGFont.display(24)).monospacedDigit()
                    .multilineTextAlignment(.trailing)
                    .focused($focus, equals: field)
                    .frame(width: 84)
                    .padding(.horizontal, 12).frame(height: 46)
                    .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(theme.text.opacity(message != nil ? 1 : (focus == field ? 0.6 : 0)),
                                          style: StrokeStyle(lineWidth: 2, dash: message != nil ? [5, 4] : []))
                    }
                    .onChange(of: text.wrappedValue) { _, new in
                        let clean = Self.sanitize(new, decimals: decimals)
                        if clean != new { text.wrappedValue = clean }
                        if valid(field) == true { touched.insert(field) }
                    }
                    .accessibilityLabel(label)
                    .accessibilityIdentifier("onboarding.field.\(field)")
                trailing().frame(width: 72, alignment: .leading)
            }
            if let message {
                Text(message).font(.pg(size: 12)).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 8)
    }

    private func unitLabel(_ text: String) -> some View { Text(text).font(.pg(size: 13)).muted() }

    /// kg / lb for the weight field; the typed number is converted so the weight stays the same.
    private var unitSwitch: some View {
        HStack(spacing: 0) {
            ForEach(WeightUnit.allCases, id: \.self) { option in
                Button {
                    guard option != unit else { return }
                    if let kg = weightKg { weightText = option.number(kg).replacingOccurrences(of: ",", with: "") }
                    if let kg = muscleKg { muscleText = option.number(kg).replacingOccurrences(of: ",", with: "") }
                    unitRaw = option.rawValue
                } label: {
                    Text(option.symbol).font(.pg(size: 12, weight: .bold))
                        .frame(width: 32, height: 28)
                        .foregroundStyle(option == unit ? theme.onAccent : theme.text.opacity(0.6))
                        .background(option == unit ? AnyShapeStyle(theme.accentColor) : AnyShapeStyle(Color.clear), in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(option.displayName)
                .accessibilityAddTraits(option == unit ? .isSelected : [])
            }
        }
        .padding(3)
        .background(.primary.opacity(0.08), in: Capsule())
    }

    // MARK: Values

    static let sampleRecovery: [Muscle: RecoveryStatus] = [
        .chest: .fatigued, .triceps: .fatigued, .shoulder: .recovering, .biceps: .recovering, .back: .recovering,
        .abs: .recovered, .quadriceps: .recovered, .hamstring: .recovered, .glute: .recovered, .calf: .recovered,
    ]

    /// Monday first; weekday numbers are Calendar's (1 = Sunday).
    static let weekdays: [(name: String, day: Int)] = [("월", 2), ("화", 3), ("수", 4), ("목", 5), ("금", 6), ("토", 7), ("일", 1)]
    static func dayName(_ weekday: Int) -> String { weekdays.first { $0.day == weekday }?.name ?? "" }

    /// Digits only, or with one decimal point and one decimal for the decimal fields.
    static func sanitize(_ text: String, decimals: Bool) -> String {
        let allowed = text.replacingOccurrences(of: ",", with: ".").filter { $0.isASCII && ($0.isNumber || (decimals && $0 == ".")) }
        guard decimals, let dot = allowed.firstIndex(of: ".") else { return String(allowed.prefix(3)) }
        let whole = allowed[..<dot].prefix(3)
        let fraction = allowed[allowed.index(after: dot)...].filter { $0 != "." }.prefix(1)
        return String(whole) + "." + String(fraction)
    }

    private static func number(_ text: String) -> Double? {
        text.isEmpty ? nil : Double(text)
    }

    private var heightCm: Double? { Self.number(heightText) }
    private var weightKg: Double? { Self.number(weightText).map(unit.kg(from:)) }
    private var age: Int? { Int(ageText) }
    private var bodyFat: Double? { Self.number(bodyFatText) }
    private var muscleKg: Double? { Self.number(muscleText).map(unit.kg(from:)) }

    /// nil while empty, else whether the number is in range.
    private func valid(_ field: Field) -> Bool? {
        switch field {
        case .height: heightCm.map(BodyBasics.heightRange.contains)
        case .weight: weightKg.map { BodyBasics.weightRange.contains(($0 * 10).rounded() / 10) }
        case .age: age.map(BodyBasics.ageRange.contains)
        case .bodyFat: bodyFat.map { (3...60).contains($0) }
        case .muscle: muscleKg.map { $0 >= 5 && $0 < (weightKg ?? 250) }
        }
    }

    /// Shown once the field has been left with a number out of range.
    private func error(_ field: Field) -> String? {
        guard touched.contains(field), valid(field) == false else { return nil }
        func range(_ low: Double, _ high: Double, _ symbol: String) -> String {
            "\(low.formatted())~\(high.formatted())\u{00A0}\(symbol) 사이로 적어 주세요"
        }
        switch field {
        case .height: return range(120, 230, "cm")
        case .weight: return range(unit.display(30).rounded(), unit.display(250).rounded(), unit.symbol)
        case .age: return range(14, 90, "세")
        case .bodyFat: return range(3, 60, "%")
        case .muscle: return "체중보다 가볍게, \(unit.number(5))\(unit.symbol) 이상으로 적어 주세요"
        }
    }

    private var nextField: Field? {
        let order: [Field] = showComposition ? [.height, .weight, .age, .bodyFat, .muscle] : [.height, .weight, .age]
        guard let focus, let i = order.firstIndex(of: focus), i + 1 < order.count else { return nil }
        return order[i + 1]
    }

    private var biologicalSex: BiologicalSex? {
        switch sex {
        case .male: .male
        case .female: .female
        default: nil
        }
    }

    private var answers: ProgramAnswers {
        ProgramAnswers(goals: Set(goals), experience: experience ?? .new, days: days, place: place,
                       sex: biologicalSex, bodyweightKg: valid(.weight) == true ? weightKg : nil)
    }

    private func toggle(_ goal: ProgramAnswers.Goal) {
        if let i = goals.firstIndex(of: goal) {
            goals.remove(at: i)
        } else {
            if goals.count >= 2 { goals.removeFirst() }
            goals.append(goal)
        }
    }

    private func muscleLevels(_ routine: Routine) -> [Muscle: MuscleIntensity] {
        var loads: [Muscle: Double] = [:]
        for item in routine.items {
            for c in store.exercise(id: item.exerciseID)?.contributions ?? [] { loads[c.muscle, default: 0] += c.weight * Double(item.sets) }
        }
        return MuscleIntensity.levels(loads: loads)
    }

    // MARK: Flow

    private func closeRestore() {
        let restored = restoreResult?.restored == true
        restoreResult = nil
        if restored {
            UserDefaults.standard.set(true, forKey: Onboarding.doneKey)
            onDone()
        }
    }

    /// Saves what was typed and chosen so far; skipped pages keep their defaults.
    private func finish() {
        focus = nil
        if let heightCm, let weightKg, let age, valid(.height) == true, valid(.weight) == true, valid(.age) == true {
            store.setBodyBasics(BodyBasics(sex: biologicalSex, heightCm: heightCm, weightKg: (weightKg * 10).rounded() / 10, age: age))
            if showComposition, let biologicalSex, let bodyFat, valid(.bodyFat) == true {
                try? store.addBodyComposition(BodyComposition(date: .now, sex: biologicalSex, heightCm: heightCm,
                                                              weightKg: (weightKg * 10).rounded() / 10, bodyFatPercent: bodyFat,
                                                              skeletalMuscleKg: valid(.muscle) == true ? muscleKg : nil, source: .manual))
            }
        }
        if planAccepted, let plan { store.applyPlan(plan) }
        if remindersOn {
            let parts = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
            UserDefaults.standard.set((parts.hour ?? 19) * 60 + (parts.minute ?? 0), forKey: WorkoutReminder.minutesKey)
            Task {
                let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
                UserDefaults.standard.set(granted, forKey: WorkoutReminder.enabledKey)
                store.planDidChange()
            }
        }
        UserDefaults.standard.set(true, forKey: Onboarding.doneKey)
        onDone()
    }
}
