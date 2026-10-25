import SwiftUI

enum MyRoute: Hashable {
    case settings, theme, library, physical, strength, stickers, titles, body3D
    case collection(String)
}

struct MyPageView: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    @Environment(AppNavigator.self) private var navigator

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
            case "titles": return .titles
            case "body3d": return .body3D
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
    @AppStorage(StickerTitles.featuredKey) private var featuredID = ""
    @AppStorage("myShelf") private var shelf: Shelf = .stickers
    @Environment(ProfileStore.self) private var profile

    /// What the grid at the bottom shows, like the tabs under a profile.
    enum Shelf: String, CaseIterable { case stickers = "스티커", titles = "칭호", days = "기록" }

    var body: some View {
        NavigationStack(path: Binding(get: { navigator.myPath }, set: { navigator.myPath = $0 })) {
            PGScreen(title: "MY PAGE", trailing: {
                NavigationLink(value: MyRoute.settings) { PGIconButtonLabel(systemName: "gearshape.fill") }
                    .buttonStyle(.plain)
                    .accessibilityLabel("설정")
                    .accessibilityIdentifier("mypage.settings")
            }) {
                profileHeader
                highlights
                bodyViewerRow
                shelfTabs
                shelfContent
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
                case .titles: TitlesView(store: store)
                case .body3D: BodyViewerView()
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

    /// Photo, then the three totals beside it; name and featured title under them. Tapping the photo
    /// edits the profile, the same screen as in Settings.
    private var profileHeader: some View {
        let month = Calendar.current.dateInterval(of: .month, for: .now)
        let thisMonth = store.sessions.filter { month?.contains($0.date) ?? false }
        let featured = StickerTitles.featured(id: featuredID, earned: store.earnedTitles)
        let lifetime = WeightUnit.current.big(store.lifetimeTotalKg)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                Button { editingProfile = true } label: { avatar }
                    .buttonStyle(.plain)
                    .accessibilityLabel("프로필 편집")
                    .accessibilityIdentifier("mypage.profile")
                HStack(spacing: 0) {
                    stat("이번 달", "\(thisMonth.count)", "회")
                    stat("총 운동", "\(store.sessions.count)", "회")
                    stat("누적 무게", lifetime.value, lifetime.unit)
                }
                .accessibilityElement(children: .combine)
            }
            HStack(spacing: 8) {
                Text(profile.displayName).font(PGFont.title).lineLimit(1)
                if let featured {
                    Text(featured.name).font(.pg(size: 11.5, weight: .bold)).lineLimit(1)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .foregroundStyle(theme.onAccent).background(theme.accentColor, in: Capsule())
                }
            }
        }
    }

    /// The muscleman in several poses; one of them can be turned all the way around in 3D.
    private var bodyViewerRow: some View {
        NavigationLink(value: MyRoute.body3D) {
            HStack(spacing: 12) {
                Image("Brand/mm_apose").resizable().scaledToFill()
                    .frame(width: 44, height: 56, alignment: .top).clipped()
                    .background(Color.black).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("내 근육맨").font(PGFont.bodyBold)
                    Text("포즈 7종, 3D로 돌려 보기").font(.pg(size: 12)).muted()
                }
                Spacer(minLength: 0)
                PGChevron()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("mypage.body3d")
    }

    private var avatar: some View {
        Group {
            if let photo = profile.photo {
                Image(uiImage: photo).resizable().scaledToFill()
            } else {
                // The first letter of the name, or a person until a name is set.
                Group {
                    if let first = profile.name.trimmingCharacters(in: .whitespaces).first { Text(String(first)) }
                    else { Image(systemName: "person.fill") }
                }
                .font(.pg(size: 24, weight: .black))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.primary.opacity(0.12))
            }
        }
        .frame(width: 64, height: 64)
        .clipShape(Circle())
        .padding(3)
        .overlay(Circle().stroke(theme.text, lineWidth: 2))
    }

    private func stat(_ title: String, _ value: String, _ unit: String) -> some View {
        VStack(spacing: 3) {
            PGNumber(value: value, unit: unit, size: 22)
            Text(title).font(.pg(size: 11, weight: .bold)).muted()
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Highlights

    /// One circle per place to go, each with the one value that matters there. A circle with a dashed
    /// ring has nothing yet and says what to do.
    private var highlights: some View {
        let physical = store.physicalAssessment
        let strength = store.overallStrengthLevel
        let progress = store.stickerBook.progress(owned: store.ownedStickerIDs)
        let latest = store.recentStickers(limit: 1).first
        // Five fit across a phone, so they spread over the width instead of scrolling.
        return HStack(alignment: .top, spacing: 0) {
            NavigationLink(value: MyRoute.physical) {
                highlight(physical.map { "피지컬 \($0.score)" } ?? "피지컬 측정", empty: physical == nil) {
                    if let physical { Image(physical.grade.imageName).resizable().scaledToFit().padding(.vertical, 6) }
                    else { Image(systemName: "plus").font(.pg(size: 18, weight: .bold)).muted() }
                }
            }
            .accessibilityIdentifier("mypage.physical")
            NavigationLink(value: store.bodyCompositions.isEmpty ? MyRoute.physical : .strength) {
                highlight(strength.map { "스트렝스 \($0.displayName)" } ?? "스트렝스", empty: strength == nil) {
                    if let strength { Image(strength.plateImageName).resizable().scaledToFit().padding(9) }
                    else { Image(systemName: "plus").font(.pg(size: 18, weight: .bold)).muted() }
                }
            }
            .accessibilityIdentifier("mypage.strength")
            NavigationLink(value: MyRoute.stickers) {
                highlight("도감 \(progress.owned)", empty: latest == nil) {
                    if let latest { StickerImage(sticker: latest).padding(10) }
                    else { Image("Brand/silhouette").resizable().scaledToFit().padding(12).opacity(0.25) }
                }
            }
            .accessibilityIdentifier("mypage.stickers")
            NavigationLink(value: MyRoute.titles) {
                highlight("칭호", empty: store.earnedTitles.isEmpty) {
                    Text("\(store.earnedTitles.count)").font(PGFont.display(20))
                }
            }
            .accessibilityIdentifier("mypage.titles")
            // Sharing the totals is a place too, not a second icon next to settings.
            if !store.sessions.isEmpty {
                Button { sharing = true } label: {
                    highlight("기록 카드", empty: false) {
                        Image(systemName: "square.and.arrow.up").font(.pg(size: 19, weight: .bold))
                    }
                }
                .accessibilityIdentifier("mypage.share")
            }
        }
        .buttonStyle(.plain)
    }

    private func highlight<Inside: View>(_ label: String, empty: Bool, @ViewBuilder inside: () -> Inside) -> some View {
        VStack(spacing: 6) {
            inside()
                .frame(width: 58, height: 58)
                .background(.primary.opacity(0.07), in: Circle())
                .clipShape(Circle())
                .padding(3)
                .overlay(
                    Circle().strokeBorder(.primary.opacity(empty ? 0.3 : 0.55),
                                          style: StrokeStyle(lineWidth: 1.5, dash: empty ? [4, 3] : []))
                )
            Text(label).font(.pg(size: 11, weight: .bold)).lineLimit(1).minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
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
        case .titles: titleShelf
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

    @ViewBuilder
    private var titleShelf: some View {
        let earned = store.earnedTitles
        if earned.isEmpty {
            Text("스티커를 모으고 무게를 쌓으면 칭호를 받아요").font(.pg(size: 13)).muted()
                .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
        } else {
            let featured = StickerTitles.featured(id: featuredID, earned: earned)
            ChipFlow(items: ([featured?.name].compactMap { $0 }) + earned.filter { $0.id != featured?.id }.reversed().map(\.name),
                     highlight: featured?.name)
        }
        moreLink("칭호 전체 보기", value: .titles, detail: "\(earned.count) / \(StickerTitles.all().count)")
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

/// Wrapping row of small capsules; one can be highlighted with the accent.
struct ChipFlow: View {
    @Environment(\.theme) private var theme
    let items: [String]
    var highlight: String?

    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(items, id: \.self) { item in
                Text(item).font(.pg(size: 11.5, weight: .bold)).lineLimit(1)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .foregroundStyle(item == highlight ? theme.onAccent : theme.cardText)
                    .background(item == highlight ? AnyShapeStyle(theme.accentColor) : AnyShapeStyle(.primary.opacity(0.12)), in: Capsule())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private extension Array {
    func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map { Array(self[$0..<Swift.min($0 + size, count)]) }
    }
}
