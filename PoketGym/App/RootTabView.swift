import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case home, routine, insight, mypage

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: "홈"
        case .routine: "루틴"
        case .insight: "분석"
        case .mypage: "마이"
        }
    }

    var icon: String {
        switch self {
        case .home: "house"
        case .routine: "list.bullet.clipboard"
        case .insight: "chart.bar"
        case .mypage: "person.crop.circle"
        }
    }

    var selectedIcon: String {
        switch self {
        case .home: "house.fill"
        case .routine: "list.bullet.clipboard.fill"
        case .insight: "chart.bar.fill"
        case .mypage: "person.crop.circle.fill"
        }
    }
}

struct RootTabView: View {
    @State private var workoutStore: WorkoutStore
    @State private var navigator: AppNavigator
    @State private var showingStart = false
    @State private var showingActive = false
    @State private var sharedSession: WorkoutSession?
    @State private var sharingSummary = false
    @State private var profile = ProfileStore()
    @State private var onboarding: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var scenePhase
    /// Read here only so a unit change rebuilds every screen with the new unit.
    @AppStorage(WeightUnit.storageKey) private var unitRaw = WeightUnit.kg.rawValue

    init(store: WorkoutStore) {
        _workoutStore = State(initialValue: store)
        _onboarding = State(initialValue: Onboarding.shouldShow(store: store))
        let env = ProcessInfo.processInfo.environment
        var page = InsightsView.Page.today
        #if DEBUG
        switch env["PG_PAGE"] {
        case "training": page = .training
        case "body": page = .body
        default: break
        }
        #endif
        _navigator = State(initialValue: AppNavigator(tab: env["PG_TAB"].flatMap(AppTab.init(rawValue:)) ?? .home,
                                                      insightPage: page, myPath: MyPageView.initialPath()))
    }

    /// The flat look everywhere; the card option was removed from Settings because the difference was too small to choose.
    private var surface: SurfaceStyle { .flat }

    private var theme: Theme {
        Theme.default
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            ForEach(AppTab.allCases) { item in
                content(for: item)
                    .opacity(navigator.tab == item ? 1 : 0)
                    .allowsHitTesting(navigator.tab == item)
                    .accessibilityHidden(navigator.tab != item)
            }
            // Every tab stays alive behind the others, so only the routine tab's own detail may hide the bar.
            if !(navigator.hidesTabBar && navigator.tab == .routine) {
                VStack(spacing: 8) {
                    if workoutStore.activeWorkout != nil, !showingActive {
                        MiniWorkoutBar(store: workoutStore) { showingActive = true }
                    }
                    PGTabBar(tab: $navigator.tab, hasActiveWorkout: workoutStore.activeWorkout != nil) { start() }
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .overlay(alignment: .top) {
            if let warning = workoutStore.storageWarning { StorageWarningBanner(text: warning) }
        }
        // Watch numbers and the reminder schedule are brought up to date on launch and on every return.
        .task { await refreshOutside() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await refreshOutside() } }
            if phase == .background { WidgetPublisher.publish(workoutStore) }
        }
        // Home-screen widgets follow every finished, edited or deleted workout and every new sticker.
        .task(id: widgetKey) { WidgetPublisher.publish(workoutStore) }
        .onChange(of: navigator.wantsStart) { _, wants in
            guard wants else { return }
            navigator.wantsStart = false
            start()
        }
        // Fonts read the text size when a view is built, so a change in Settings rebuilds the screens;
        // the cap keeps fixed-height rows and the tab bar from breaking at the largest sizes.
        .id("\(typeSize)-\(unitRaw)")
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .environment(\.theme, theme)
        .environment(\.surfaceStyle, surface)
        .environment(profile)
        .environment(navigator)
        .preferredColorScheme(theme.colorScheme)
        .tint(theme.text)
        .sheet(isPresented: $showingStart) {
            StartSheet(store: workoutStore) { showingStart = false; showingActive = true }
                .environment(\.theme, theme)
                .environment(\.surfaceStyle, surface)
                .preferredColorScheme(theme.colorScheme)
        }
        .fullScreenCover(isPresented: $showingActive) {
            NavigationStack { ActiveWorkoutView(store: workoutStore) }
                .environment(\.theme, theme)
                .environment(\.surfaceStyle, surface)
                .preferredColorScheme(theme.colorScheme)
        }
        .overlay {
            if let completion = workoutStore.pendingCompletion {
                PostWorkoutView(completion: completion, store: workoutStore)
                    .environment(\.theme, theme)
                    .environment(\.surfaceStyle, surface)
                    .environment(navigator)
                    .transition(.move(edge: .bottom))
            }
        }
        .animation(.snappy, value: workoutStore.pendingCompletion?.id)
        .onChange(of: workoutStore.activeWorkout == nil) { _, finished in
            // A workout started anywhere (home, routine, start sheet) opens full screen right away.
            showingStart = false
            showingActive = !finished
        }
        .fullScreenCover(isPresented: $onboarding) {
            OnboardingView(store: workoutStore) { onboarding = false }
                .environment(\.theme, theme)
                .environment(profile)
                .preferredColorScheme(theme.colorScheme)
        }
        .fullScreenCover(isPresented: $sharingSummary) {
            ShareStudioView(content: ShareContent(summaryOf: workoutStore), store: workoutStore)
                .environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
        .fullScreenCover(item: $sharedSession) { session in
            ShareStudioView(content: ShareContent(session: session, store: workoutStore), store: workoutStore)
                .environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
        #if DEBUG
        .task { applyDebugScreen() }
        #endif
    }

    private var widgetKey: String {
        let store = workoutStore
        return "\(store.sessions.count)-\(store.sessions.first?.id.uuidString ?? "")-\(store.lifetimeTotalKg)-\(store.ownedStickerIDs.count)-\(unitRaw)-\(store.todayRoutine?.id.uuidString ?? "")"
    }

    private func refreshOutside() async {
        workoutStore.planDidChange()
        await workoutStore.refreshHealthIfConnected()
    }

    private func start() {
        if workoutStore.activeWorkout != nil { showingActive = true } else { showingStart = true }
    }

    #if DEBUG
    /// Design-review shortcuts: `PG_SCREEN=start|workout|post|share|sharesummary` jumps straight to that screen.
    private func applyDebugScreen() {
        guard let screen = ProcessInfo.processInfo.environment["PG_SCREEN"] else { return }
        switch screen {
        case "start":
            showingStart = true
        case "share":
            sharedSession = workoutStore.sessions.first
        case "sharesummary":
            sharingSummary = true
        case "workout", "post":
            guard workoutStore.activeWorkout != nil || (try? workoutStore.startWorkout(from: workoutStore.todayRoutine ?? SampleData.routines[0])) != nil,
                  let first = workoutStore.activeWorkout?.exerciseIDs.first else { return }
            let reps = screen == "post" ? 5 : 8
            for _ in 0..<(screen == "post" ? 5 : 2) { _ = try? workoutStore.addSet(exerciseID: first, weight: screen == "post" ? 110 : 70, reps: reps) }
            if screen == "post" { _ = try? workoutStore.finishWorkout() } else { showingActive = true }
        default: break
        }
    }
    #endif

    @ViewBuilder
    private func content(for tab: AppTab) -> some View {
        switch tab {
        case .home: HomeView(store: workoutStore) { showingStart = true }
        case .routine: RoutineListView(store: workoutStore)
        case .insight: InsightsView(store: workoutStore)
        case .mypage: MyPageView(store: workoutStore)
        }
    }
}

// MARK: - Tab bar

/// Floating tab bar: the four tabs in one rounded bar, and the start button as its own circle on the
/// right (the start button turns into a dumbbell while a workout is running). The selection moves
/// like a drop of water: the leading edge races ahead, the trailing edge follows, so it stretches
/// toward the new tab and settles there.
struct PGTabBar: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var tab: AppTab
    let hasActiveWorkout: Bool
    let onStart: () -> Void
    /// Left and right edge of the selection, in tab indexes.
    @State private var lead = 0.0
    @State private var trail = 0.0

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 0) {
                ForEach(AppTab.allCases) { item in button(item) }
            }
            .background(alignment: .leading) {
                GeometryReader { proxy in
                    let w = proxy.size.width / CGFloat(AppTab.allCases.count)
                    Capsule().fill(ink.opacity(0.12))
                        .frame(width: w * CGFloat(trail - lead + 1), height: proxy.size.height)
                        .offset(x: w * CGFloat(lead))
                }
            }
            .padding(5)
            .frame(height: 64)
            .background(barFill, in: Capsule())
            .overlay(Capsule().stroke(theme.text.opacity(0.1), lineWidth: 1))
            Button(action: onStart) {
                PGIconView(icon: hasActiveWorkout ? .dumbbell : .play, size: 24)
                    .frame(width: 54, height: 54)
                    .foregroundStyle(theme.onActionFill)
                    .background(theme.actionFill, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(hasActiveWorkout ? "운동 이어하기" : "운동 시작")
            .accessibilityIdentifier("tab.start")
        }
        .shadow(color: .black.opacity(0.28), radius: 14, y: 6)
        .padding(.horizontal, PGMetric.screenPadding)
        .padding(.top, 8)
        .padding(.bottom, 2)
        .background(
            // Solid from the bar's top edge down, so nothing scrolled underneath shows through around it.
            LinearGradient(colors: [theme.bg.opacity(0), theme.bg], startPoint: .top, endPoint: .init(x: 0.5, y: 0.3))
                .ignoresSafeArea()
                .allowsHitTesting(false)
        )
        .onAppear { lead = Self.index(tab); trail = lead }
        .onChange(of: tab) { old, new in moveSelection(from: Self.index(old), to: Self.index(new)) }
    }

    static func index(_ tab: AppTab) -> Double { Double(AppTab.allCases.firstIndex(of: tab) ?? 0) }

    private func moveSelection(from old: Double, to new: Double) {
        guard !reduceMotion else { lead = new; trail = new; return }
        let fast = Animation.spring(response: 0.26, dampingFraction: 0.82)
        let slow = Animation.spring(response: 0.48, dampingFraction: 0.72).delay(0.05)
        if new > old {
            withAnimation(fast) { trail = new }
            withAnimation(slow) { lead = new }
        } else {
            withAnimation(fast) { lead = new }
            withAnimation(slow) { trail = new }
        }
    }

    /// The bar is the card color, nudged toward the text color when the card matches the background.
    private var barFill: some ShapeStyle {
        theme.card == theme.background ? AnyShapeStyle(theme.text.opacity(0.1)) : AnyShapeStyle(theme.cardColor)
    }

    private var ink: Color { theme.card == theme.background ? theme.text : theme.cardText }

    private func button(_ item: AppTab) -> some View {
        let on = tab == item
        return Button { tab = item } label: {
            // A word under each icon: the clipboard and the bars are not obvious on a first launch.
            VStack(spacing: 2) {
                Image(systemName: on ? item.selectedIcon : item.icon).font(.system(size: 19, weight: on ? .semibold : .regular))
                    .frame(height: 24)
                Text(item.title).font(.system(size: 10.5, weight: on ? .bold : .medium)).lineLimit(1)
            }
                .frame(maxWidth: .infinity).frame(height: 54)
            .foregroundStyle(ink.opacity(on ? 1 : 0.5))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.title)
        .accessibilityIdentifier("tab.\(item.rawValue)")
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Appears above the tab bar while a workout is running and its screen is closed: accent-colored
/// so it is hard to miss, with the live clock and a clear way back in.
struct MiniWorkoutBar: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    let onOpen: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 12) {
                PGIconView(icon: .dumbbell, size: 30)
                    .scaleEffect(pulse ? 1.08 : 1)
                VStack(alignment: .leading, spacing: 1) {
                    Text("운동 중").font(.pg(size: 11, weight: .bold)).opacity(0.75)
                    Text(store.activeWorkout?.routineName ?? "자유 운동").font(.pg(size: 15, weight: .bold)).lineLimit(1)
                }
                Spacer(minLength: 6)
                if let workout = store.activeWorkout { WorkoutClock(workout: workout, size: 20) }
                Text("이어하기").font(.pg(size: 13, weight: .bold)).lineLimit(1).fixedSize()
                    .padding(.horizontal, 12).frame(height: 32)
                    .background(theme.onAccent.opacity(0.18), in: Capsule())
            }
            .padding(.horizontal, 16)
            .frame(height: 62)
            .foregroundStyle(theme.onAccent)
            .background(theme.accentColor, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: .black.opacity(0.25), radius: 8, y: 3)
            .padding(.horizontal, PGMetric.screenPadding)
        }
        .buttonStyle(.plain)
        // A few beats to catch the eye, then still; the clock keeps moving on its own.
        .task {
            guard !reduceMotion else { return }
            for _ in 0..<3 {
                withAnimation(.easeInOut(duration: 0.9)) { pulse = true }
                try? await Task.sleep(for: .seconds(0.9))
                withAnimation(.easeInOut(duration: 0.9)) { pulse = false }
                try? await Task.sleep(for: .seconds(0.9))
            }
        }
        .accessibilityLabel("운동 중, 이어하기")
        .accessibilityIdentifier("miniWorkoutBar")
    }
}

/// A thin bar at the top while saving is not working, so a lost workout never comes as a surprise.
private struct StorageWarningBanner: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill").font(.pg(size: 13, weight: .bold))
            Text(text).font(.pg(size: 12, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: 0xB3261E), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.horizontal, PGMetric.screenPadding)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("storageWarning")
    }
}
