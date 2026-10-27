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

/// Four short pages on the first launch: what the app does, name and unit, a program to start from,
/// then Health and reminders. Everything but the first page can be skipped and changed later in Settings.
struct OnboardingView: View {
    @Environment(\.theme) private var theme
    @Environment(ProfileStore.self) private var profile
    let store: WorkoutStore
    let onDone: () -> Void

    enum Step: Int, CaseIterable { case welcome, profile, program, connect }
    /// The starter routines the install came with, kept as they are.
    private static let keepStarter = "keep"

    @State private var step = Step.welcome
    @State private var name = ""
    @AppStorage(WeightUnit.storageKey) private var unitRaw = WeightUnit.kg.rawValue
    @State private var program: String = OnboardingView.keepStarter
    @State private var healthState: ConnectState = .idle
    @State private var remindersOn = false
    @State private var reminderTime = Calendar.current.date(bySettingHour: 19, minute: 0, second: 0, of: .now) ?? .now
    @FocusState private var naming: Bool

    enum ConnectState { case idle, working, done }

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        switch step {
                        case .welcome: welcome
                        case .profile: profilePage
                        case .program: programPage
                        case .connect: connectPage
                        }
                    }
                    .padding(.horizontal, PGMetric.screenPadding)
                    .padding(.top, 12).padding(.bottom, 24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .id(step)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
                }
                .scrollDismissesKeyboard(.interactively)
                Button(step == .connect ? "시작하기" : "다음") { next() }
                    .buttonStyle(PGButtonStyle(height: 56))
                    .padding(.horizontal, PGMetric.screenPadding).padding(.bottom, 12)
                    .accessibilityIdentifier("onboarding.next")
            }
            .foregroundStyle(theme.text)
        }
        .animation(.snappy, value: step)
        .onAppear {
            name = profile.name
            #if DEBUG
            // Design review: PG_ONBOARDING_STEP=2 opens on that page.
            if let raw = ProcessInfo.processInfo.environment["PG_ONBOARDING_STEP"].flatMap(Int.init), let s = Step(rawValue: raw) { step = s }
            #endif
        }
    }

    private var topBar: some View {
        HStack(spacing: 6) {
            ForEach(Step.allCases, id: \.self) { s in
                Capsule().fill(s.rawValue <= step.rawValue ? theme.text : theme.text.opacity(0.18))
                    .frame(width: s == step ? 22 : 8, height: 6)
            }
            Spacer()
            if step != .welcome {
                Button("건너뛰기") { finish() }
                    .font(.pg(size: 14, weight: .semibold)).muted()
                    .accessibilityIdentifier("onboarding.skip")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(Step.allCases.count)단계 중 \(step.rawValue + 1)단계")
        .padding(.horizontal, PGMetric.screenPadding).frame(height: 52)
    }

    // MARK: Pages

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 24) {
            Image("Brand/mm_victory").resizable().scaledToFit().frame(height: 200).frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Text(AppInfo.displayName).font(PGFont.display(40))
                Text("오늘 든 무게가 스티커가 되는 운동 기록").font(.pg(size: 18, weight: .bold))
            }
            VStack(alignment: .leading, spacing: 14) {
                point("checkmark.circle.fill", "세트를 체크하듯 기록해요", "무게와 횟수는 지난번 기록으로 미리 채워져요")
                point("seal.fill", "든 무게만큼 스티커를 받아요", "총 2,750kg을 들면 \"딜로포사우루스 6마리만큼\"처럼요")
                point("figure.strengthtraining.traditional", "근육별 회복과 균형을 보여 줘요", "애플워치 수면과 심박으로 오늘 컨디션도 알려 줘요")
            }
        }
    }

    private var profilePage: some View {
        VStack(alignment: .leading, spacing: 24) {
            heading("어떻게 불러 드릴까요?", "기록 카드와 마이 페이지에 보여요. 비워 둬도 돼요.")
            TextField("이름 또는 닉네임", text: $name)
                .font(.pg(size: 18, weight: .semibold)).focused($naming).submitLabel(.done)
                .padding(.horizontal, 16).frame(minHeight: 54)
                .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .accessibilityIdentifier("onboarding.name")
            VStack(alignment: .leading, spacing: 10) {
                Text("무게 단위").font(PGFont.section)
                HStack(spacing: 10) {
                    ForEach(WeightUnit.allCases, id: \.self) { unit in
                        choice(unit.displayName, selected: unitRaw == unit.rawValue) { unitRaw = unit.rawValue }
                    }
                }
                Text("나중에 설정에서 바꿔도 기록은 그대로예요").font(.pg(size: 12)).muted()
            }
        }
    }

    private var programPage: some View {
        VStack(alignment: .leading, spacing: 20) {
            heading("어떤 루틴으로 시작할까요?", "요일에 맞춰 계획까지 짜 드려요. 루틴은 언제든 고칠 수 있어요.")
            VStack(spacing: 10) {
                programRow(id: Self.keepStarter, title: "기본 3개 루틴", detail: "가슴과 삼두, 등과 이두, 하체를 차례로", days: nil)
                ForEach(SplitTemplate.allCases) { split in
                    programRow(id: split.rawValue, title: split.rawValue,
                               detail: split.routines.map(\.name).joined(separator: ", "), days: split.suggestedDays)
                }
            }
        }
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
            Text(detail).font(PGFont.body).muted().fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 8)
    }

    private func point(_ icon: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).font(.pg(size: 18, weight: .bold)).frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(PGFont.bodyBold)
                Text(detail).font(.pg(size: 13)).muted().fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func choice(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.pg(size: 15, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity).frame(height: 50)
                .foregroundStyle(selected ? theme.onAccent : theme.text)
                .background(selected ? AnyShapeStyle(theme.accentColor) : AnyShapeStyle(Color.primary.opacity(0.08)), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func programRow(id: String, title: String, detail: String, days: [Int]?) -> some View {
        let on = program == id
        let names = ["일", "월", "화", "수", "목", "금", "토"]
        return Button { program = id } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(title).font(PGFont.bodyBold)
                        if let days { Text(days.map { names[$0 - 1] }.joined(separator: " ")).font(.pg(size: 12, weight: .semibold)).muted() }
                    }
                    Text(detail).font(.pg(size: 12)).muted().lineLimit(2).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.pg(size: 22))
                    .foregroundStyle(on ? theme.text : theme.text.opacity(0.3))
            }
            .padding(14)
            .background(.primary.opacity(on ? 0.14 : 0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("onboarding.program.\(id)")
    }

    // MARK: Flow

    private func next() {
        naming = false
        guard let following = Step(rawValue: step.rawValue + 1) else { return finish() }
        step = following
    }

    /// Saves what was chosen so far; skipped pages keep their defaults.
    private func finish() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { profile.name = trimmed }
        if let split = SplitTemplate(rawValue: program) { store.applySplit(split) }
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
