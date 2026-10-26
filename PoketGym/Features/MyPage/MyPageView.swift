import SwiftUI

enum MyRoute: Hashable {
    case settings, theme, library, physical, strength, stickers, nutrition
    case collection(String)
}

struct MyPageView: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    @Environment(AppNavigator.self) private var navigator
    @Environment(NutritionStore.self) private var nutrition
    @AppStorage(NutritionSettings.enabledKey) private var nutritionEnabled = true

    /// `PG_PUSH=settings,stickers,collection:predators` opens those screens on launch (design review).
    static func initialPath() -> [MyRoute] {
        #if DEBUG
        let raw = ProcessInfo.processInfo.environment["PG_PUSH"] ?? ""
        return raw.split(separator: ",").compactMap { part -> MyRoute? in
            let value = String(part)
            if value.hasPrefix("collection:") { return .collection(String(value.dropFirst(11))) }
            switch value {
            case "settings": return .settings
            case "theme": return .theme
            case "library": return .library
            case "physical": return .physical
            case "strength": return .strength
            case "stickers": return .stickers
            case "nutrition": return .nutrition
            default: return nil
            }
        }
        #else
        return []
        #endif
    }

    @State private var sharing = false
    @State private var editingProfile = false
    @State private var openedSticker: Sticker?
    @State private var openedDay: DaySelection?
    @AppStorage("myShelf") private var shelf: Shelf = .stickers
    @Environment(ProfileStore.self) private var profile

    /// What the grid at the bottom shows, like the tabs under a profile.
    enum Shelf: String, CaseIterable { case stickers = "스티커", days = "기록" }

    var body: some View {
        NavigationStack(path: Binding(get: { navigator.myPath }, set: { navigator.myPath = $0 })) {
            PGScreen(title: "MY PAGE", trailing: {
                NavigationLink(value: MyRoute.settings) { PGIconButtonLabel(systemName: "gearshape.fill") }
                    .buttonStyle(.plain)
                    .accessibilityLabel("설정")
                    .accessibilityIdentifier("mypage.settings")
            }) {
                profileHeader
                stickerGrid
                recordsSection
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: MyRoute.self) { route in
                switch route {
                case .settings: SettingsView(store: store)
                case .theme: ThemePickerView()
                case .library: ExerciseLibraryView(exercises: store.exercises)
                case .physical: PhysicalLevelView(store: store)
                case .strength: StrengthLevelView(store: store)
                case .stickers: StickerBookView(store: store)
                case .nutrition: NutritionSetupView(store: store, nutrition: nutrition)
                case .collection(let id):
                    if let collection = StickerCollections.all.first(where: { $0.id == id }) {
                        CollectionDetailView(collection: collection, store: store)
                    }
                }
            }
        }
        .fullScreenCover(isPresented: $sharing) {
            ShareStudioView(content: ShareContent(summaryOf: store), store: store)
                .environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
        .sheet(isPresented: $editingProfile) {
            ProfileEditView(store: store).environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
        .sheet(item: $openedSticker) { sticker in
            StickerDetailSheet(sticker: sticker, earned: store.firstEarnedDate(of: sticker.id))
                .environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
        .sheet(item: $openedDay) { DayDetailSheet(store: store, day: $0.date).environment(\.theme, theme).preferredColorScheme(theme.colorScheme) }
    }

    // MARK: Profile

    /// Big totals on the left, the physical trophy behind them on the right, then the two level pills
    /// and the sticker book row. Tapping the avatar edits the profile, the same screen as in Settings.
    private var profileHeader: some View {
        let month = Calendar.current.dateInterval(of: .month, for: .now)
        let thisMonth = store.sessions.filter { month?.contains($0.date) ?? false }
        let lifetime = WeightUnit.current.big(store.lifetimeTotalKg)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Button { editingProfile = true } label: { avatar(28) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("프로필 편집")
                    .accessibilityIdentifier("mypage.profile")
                Text(profile.displayName).font(.pg(size: 15, weight: .bold)).lineLimit(1)
            }
            ZStack(alignment: .topTrailing) {
                trophy
                VStack(alignment: .leading, spacing: 16) {
                    stat("누적 무게", lifetime.value, lifetime.unit, size: 40)
                    stat("이번 달", "\(thisMonth.count)", "회", size: 40)
                    stat("총 운동", "\(store.sessions.count)", "회", size: 40)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
            HStack(spacing: 10) {
                physicalPill
                strengthPill
            }
            nutritionPill
        }
    }

    /// The physical grade trophy, large on the right; opens the physical level screen.
    private var trophy: some View {
        let physical = store.physicalAssessment
        return NavigationLink(value: MyRoute.physical) {
            Group {
                if let physical {
                    Image(physical.grade.imageName).resizable().scaledToFit()
                } else {
                    Image("Brand/mm_apose").resizable().scaledToFit()
                }
            }
            .frame(width: 170, height: 260)
            .offset(x: 10)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(physical.map { "피지컬 \($0.grade.displayName) \($0.score)" } ?? "피지컬 측정")
        .accessibilityIdentifier("mypage.physical")
    }

    private func levelPill<Icon: View>(_ title: String, @ViewBuilder icon: () -> Icon) -> some View {
        HStack(spacing: 8) {
            icon()
            Text(title).font(.pg(size: 14, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .padding(.leading, 8).padding(.trailing, 14).frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .background(.primary.opacity(0.1), in: Capsule())
    }

    /// The day's calorie and protein goal, or the way to set it; opens the nutrition goal screen.
    @ViewBuilder
    private var nutritionPill: some View {
        if nutritionEnabled {
            let goal = nutrition.targets(trained: true)
            NavigationLink(value: MyRoute.nutrition) {
                levelPill(goal.map { "식단 \($0.kcal.kcalText)kcal · 단백질 \($0.protein)g" } ?? "식단 목표 정하기") {
                    Image(systemName: "fork.knife").font(.pg(size: 17, weight: .bold)).frame(width: 40, height: 40)
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("mypage.nutrition")
        }
    }

    private var physicalPill: some View {
        let physical = store.physicalAssessment
        return NavigationLink(value: MyRoute.physical) {
            levelPill(physical.map { "\($0.grade.displayName) \($0.score)" } ?? "피지컬 측정") {
                if let physical { Image(physical.grade.imageName).resizable().scaledToFit().frame(width: 40, height: 40) }
                else { Image(systemName: "figure.arms.open").font(.pg(size: 20)).frame(width: 40, height: 40) }
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("mypage.physicalPill")
    }

    /// The overall strength plate and level; opens the strength screen.
    private var strengthPill: some View {
        let strength = store.overallStrengthLevel
        return NavigationLink(value: store.bodyCompositions.isEmpty ? MyRoute.physical : .strength) {
            levelPill(strength.map { "스트렝스 \($0.displayName)" } ?? "스트렝스") {
                Image((strength ?? .beginner).plateImageName).resizable().scaledToFit()
                    .frame(width: 40, height: 40)
                    .saturation(strength == nil ? 0 : 1).opacity(strength == nil ? 0.35 : 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("mypage.strength")
    }

    private func avatar(_ size: CGFloat) -> some View {
        Group {
            if let photo = profile.photo {
                Image(uiImage: photo).resizable().scaledToFill()
            } else {
                // The first letter of the name, or a person until a name is set.
                Group {
                    if let first = profile.name.trimmingCharacters(in: .whitespaces).first { Text(String(first)) }
                    else { Image(systemName: "person.fill") }
                }
                .font(.pg(size: size * 0.38, weight: .black))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.primary.opacity(0.12))
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .padding(3)
        .overlay(Circle().stroke(theme.text, lineWidth: 2))
    }

    private func stat(_ title: String, _ value: String, _ unit: String, size: CGFloat = 28) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            PGNumber(value: value, unit: unit, size: size)
            Text(title).font(.pg(size: 11, weight: .bold)).muted()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Shelf

    private var shelfTabs: some View {
        HStack(spacing: 0) {
            ForEach(Shelf.allCases, id: \.self) { item in
                Button { withAnimation(.snappy) { shelf = item } } label: {
                    Text(item.rawValue).font(.pg(size: 13, weight: .bold))
                        .opacity(shelf == item ? 1 : 0.5)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .overlay(alignment: .bottom) {
                            Rectangle().fill(shelf == item ? theme.text : .clear).frame(height: 2)
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(shelf == item ? .isSelected : [])
                .accessibilityIdentifier("shelf.\(item.rawValue)")
            }
        }
        .overlay(alignment: .bottom) { Rectangle().fill(.primary.opacity(0.12)).frame(height: 1) }
        .padding(.bottom, -8)
    }

    @ViewBuilder
    private var shelfContent: some View {
        switch shelf {
        case .stickers: stickerGrid
        case .days: dayGrid
        }
    }

    private let gridColumns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 3)

    /// The newest stickers, like a grid of posts; the whole book is one row below.
    @ViewBuilder
    private var stickerGrid: some View {
        let recent = store.recentStickers(limit: 12)
        if recent.isEmpty {
            firstWorkoutCard("운동을 마치면 들어 올린 무게만큼의\n스티커를 받아요")
        } else {
            LazyVGrid(columns: gridColumns, spacing: 6) {
                ForEach(recent) { sticker in
                    Button { openedSticker = sticker } label: {
                        tile(date: store.firstEarnedDate(of: sticker.id)) { StickerImage(sticker: sticker) }
                    }
                    .buttonStyle(.plain)
                }
            }
            moreLink("도감 전체 보기", value: .stickers, detail: "\(store.ownedStickerIDs.count) / \(store.stickerBook.progress(owned: store.ownedStickerIDs).total.formatted())")
        }
    }

    /// Its own section under the stickers, so the days are not a tab of the sticker grid.
    private var recordsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("기록").font(.pg(size: 15, weight: .bold))
            dayGrid
        }
    }

    /// Workout days, newest first, each shown by the first sticker of that day; tap for the day's diary.
    @ViewBuilder
    private var dayGrid: some View {
        let calendar = Calendar.current
        let days = Array(Set(store.sessions.map { calendar.startOfDay(for: $0.date) })).sorted(by: >).prefix(12)
        if days.isEmpty {
            firstWorkoutCard("운동한 날이 여기에 쌓여요")
        } else {
            LazyVGrid(columns: gridColumns, spacing: 6) {
                ForEach(Array(days), id: \.self) { day in
                    Button { openedDay = DaySelection(date: day) } label: {
                        tile(date: day) {
                            if let sticker = store.stickers(on: day).first { StickerImage(sticker: sticker) }
                            else { Image(systemName: "dumbbell.fill").font(.pg(size: 22, weight: .bold)).muted() }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(day.formatted(.ko.month().day().weekday(.wide)))
                }
            }
        }
    }

    private func tile<Inside: View>(date: Date?, @ViewBuilder inside: () -> Inside) -> some View {
        inside()
            .padding(14)
            .frame(maxWidth: .infinity)
            .aspectRatio(1, contentMode: .fit)
            .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
            .overlay(alignment: .bottomLeading) {
                if let date {
                    Text(Self.shortDate(date)).font(.pg(size: 9.5, weight: .bold)).monospacedDigit().muted()
                        .padding(.leading, 7).padding(.bottom, 5)
                }
            }
    }

    /// "10.25"
    static func shortDate(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.month, .day], from: date)
        return "\(c.month ?? 0).\(c.day ?? 0)"
    }

    private func moreLink(_ title: String, value: MyRoute, detail: String) -> some View {
        NavigationLink(value: value) {
            HStack(spacing: 6) {
                Text(title).font(.pg(size: 13, weight: .semibold))
                Spacer(minLength: 0)
                Text(detail).font(.pg(size: 12, weight: .bold)).monospacedDigit().muted()
                PGChevron()
            }
            .frame(minHeight: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Nothing collected yet: three locked stickers, what earns them, and the way to start.
    private func firstWorkoutCard(_ message: String) -> some View {
        PGEmptyCard(message: message, action: ("첫 운동 시작", { navigator.wantsStart = true })) {
            HStack(spacing: 14) {
                ForEach(["hippopotamus", "giraffe", "tiger"].compactMap { StickerCatalog.byID[$0] }) { sticker in
                    StickerImage(sticker: sticker, locked: true).frame(width: 64, height: 50)
                }
            }
        }
    }
}
