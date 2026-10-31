import SwiftUI

enum MyRoute: Hashable {
    case settings, library, physical, strength, stickers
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
            case "library": return .library
            case "physical": return .physical
            case "strength": return .strength
            case "stickers": return .stickers
            default: return nil
            }
        }
        #else
        return []
        #endif
    }

    @State private var sharing = false
    @State private var editingProfile = false
    @State private var openedDay: DaySelection?
    @Environment(ProfileStore.self) private var profile

    var body: some View {
        NavigationStack(path: Binding(get: { navigator.myPath }, set: { navigator.myPath = $0 })) {
            PGScreen(title: "MY PAGE", trailing: {
                NavigationLink(value: MyRoute.settings) { PGIconButtonLabel(systemName: "gearshape.fill") }
                    .buttonStyle(.plain)
                    .accessibilityLabel("설정")
                    .accessibilityIdentifier("mypage.settings")
            }) {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(spacing: 0) {
                        profileLine
                        levelsRow
                    }
                    totalsRow
                    if !store.sessions.isEmpty { shareButton }
                    recordsSection
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: MyRoute.self) { route in
                switch route {
                case .settings: SettingsView(store: store)
                case .library: ExerciseLibraryView(exercises: store.exercises, store: store)
                case .physical: PhysicalLevelView(store: store)
                case .strength: StrengthLevelView(store: store)
                case .stickers: StickerBookView(store: store)
                case .collection(let id):
                    if let collection = StickerCollections.all.first(where: { $0.id == id }) {
                        CollectionDetailView(collection: collection, store: store)
                    }
                }
            }
        }
        .fullScreenCover(isPresented: $sharing) {
            ShareStudioView(content: shareContent, store: store)
                .environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
        .sheet(isPresented: $editingProfile) {
            ProfileEditView(store: store).environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
        .sheet(item: $openedDay) { DayDetailSheet(store: store, day: $0.date).environment(\.theme, theme).preferredColorScheme(theme.colorScheme) }
    }

    // MARK: Profile

    /// The small avatar and name. Tapping edits the profile, the same screen as in Settings.
    private var profileLine: some View {
        Button { editingProfile = true } label: {
            HStack(spacing: 8) {
                avatar(28)
                Text(profile.displayName).font(.pg(size: 15, weight: .bold)).lineLimit(1)
                Spacer(minLength: 0)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("프로필 편집")
        .accessibilityIdentifier("mypage.profile")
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
        .padding(2)
        .overlay(Circle().stroke(theme.text, lineWidth: 1.5))
    }

    // MARK: Levels

    /// The strength plate on the left, the physical trophy in the middle, the sticker book on the right;
    /// each one opens its own screen.
    private var levelsRow: some View {
        HStack(alignment: .center, spacing: 0) {
            strengthLink.frame(maxWidth: .infinity)
            trophyLink.frame(maxWidth: .infinity)
            bookLink.frame(maxWidth: .infinity)
        }
    }

    private var strengthLink: some View {
        let strength = store.overallStrengthLevel
        return NavigationLink(value: MyRoute.strength) {
            VStack(spacing: 4) {
                Image((strength ?? .beginner).plateImageName).resizable().scaledToFit()
                    .frame(width: 72, height: 72)
                    .saturation(strength == nil ? 0 : 1).opacity(strength == nil ? 0.35 : 1)
                Text("스트렝스").font(.pg(size: 11, weight: .bold)).muted()
                Text(strength?.displayName ?? "측정 전").font(.pg(size: 15, weight: .bold)).lineLimit(1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("mypage.strength")
    }

    private var trophyLink: some View {
        let physical = store.physicalAssessment
        return NavigationLink(value: MyRoute.physical) {
            VStack(spacing: 4) {
                Group {
                    if let physical { Image(physical.grade.imageName).resizable().scaledToFit() }
                    else { Image("Brand/mm_apose").resizable().scaledToFit().saturation(0).opacity(0.35) }
                }
                .frame(height: 170)
                Text("피지컬").font(.pg(size: 11, weight: .bold)).muted()
                Text(physical.map { "\($0.grade.displayName) \($0.score)" } ?? "측정 전")
                    .font(.pg(size: 22, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("mypage.physical")
    }

    private var bookLink: some View {
        let progress = store.stickerBook.progress(owned: store.ownedStickerIDs)
        return NavigationLink(value: MyRoute.stickers) {
            VStack(spacing: 4) {
                stickerStack
                Text("도감").font(.pg(size: 11, weight: .bold)).muted()
                Text("\(progress.owned) / \(progress.total.formatted())").font(.pg(size: 15, weight: .bold)).monospacedDigit().lineLimit(1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("mypage.stickers")
    }

    /// The most recent sticker on its own.
    private var stickerStack: some View {
        Group {
            if let latest = store.recentStickers(limit: 1).first {
                StickerImage(sticker: latest)
            } else {
                StickerImage(sticker: StickerCatalog.byID["hippopotamus"] ?? StickerCatalog.all[0], locked: true)
            }
        }
        .frame(width: 84, height: 72)
        .accessibilityHidden(true)
    }

    // MARK: Totals

    private var totalsRow: some View {
        let month = Calendar.current.dateInterval(of: .month, for: .now)
        let thisMonth = store.sessions.filter { month?.contains($0.date) ?? false }
        let lifetime = WeightUnit.current.big(store.lifetimeTotalKg)
        // Each workout runs from its start to its last set.
        let seconds = store.sessions.reduce(0) { $0 + max(Int($1.sets.last?.date.timeIntervalSince($1.date) ?? 0), 0) }
        return HStack(spacing: 0) {
            stat("이번 달", "\(thisMonth.count)", "회")
            divider
            stat("총 운동", "\(store.sessions.count)", "회")
            divider
            durationStat("총 운동시간", seconds: seconds)
            divider
            stat("누적 무게", lifetime.value, lifetime.unit)
        }
        .padding(.vertical, 12)
        .overlay(alignment: .top) { Rectangle().fill(.primary.opacity(0.12)).frame(height: 1) }
        .overlay(alignment: .bottom) { Rectangle().fill(.primary.opacity(0.12)).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }

    private var divider: some View {
        Rectangle().fill(.primary.opacity(0.12)).frame(width: 1, height: 36)
    }

    /// Hours and minutes as "12시간 5분"; minutes alone under an hour.
    private func durationStat(_ title: String, seconds: Int) -> some View {
        VStack(spacing: 2) {
            if seconds >= 3600 {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    PGNumber(value: "\(seconds / 3600)", unit: "시간", size: 24)
                    PGNumber(value: "\(seconds / 60 % 60)", unit: "분", size: 24)
                }
                .lineLimit(1).minimumScaleFactor(0.5)
            } else {
                PGNumber(value: "\(seconds / 60)", unit: "분", size: 24)
            }
            Text(title).font(.pg(size: 11, weight: .bold)).muted()
        }
        .frame(maxWidth: .infinity)
    }

    private func stat(_ title: String, _ value: String, _ unit: String) -> some View {
        VStack(spacing: 2) {
            PGNumber(value: value, unit: unit, size: 24)
            Text(title).font(.pg(size: 11, weight: .bold)).muted()
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Share

    private var shareButton: some View {
        Button { sharing = true } label: {
            HStack(spacing: 8) {
                Image(systemName: "square.and.arrow.up").font(.pg(size: 14, weight: .bold))
                Text("공유 카드 만들기")
            }
        }
        .buttonStyle(PGButtonStyle())
        .accessibilityIdentifier("mypage.share")
    }

    /// The latest workout's card; the everything-so-far card before there is one.
    private var shareContent: ShareContent {
        if let latest = store.sessions.max(by: { $0.date < $1.date }) {
            return ShareContent(session: latest, store: store)
        }
        return ShareContent(summaryOf: store)
    }

    // MARK: Records

    private var recordsSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("기록").font(.pg(size: 15, weight: .bold))
            let recent = store.sessions.sorted { $0.date > $1.date }.prefix(5)
            if recent.isEmpty {
                firstWorkoutCard("운동한 날이 여기에 쌓여요")
            } else {
                ForEach(Array(recent)) { session in
                    Button { openedDay = DaySelection(date: Calendar.current.startOfDay(for: session.date)) } label: {
                        recordRow(session)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func recordRow(_ session: WorkoutSession) -> some View {
        let levels = MuscleIntensity.levels(loads: MuscleLoadCalculator().load(for: [session]))
        let parts = levels.mainMuscles(2).map(\.displayName).joined(separator: " · ")
        let volume = WeightUnit.current.big(session.volume)
        return HStack(spacing: 12) {
            Text(Self.shortDate(session.date)).font(.pg(size: 13, weight: .bold)).monospacedDigit().muted()
                .frame(width: 48, alignment: .leading)
            Text(parts.isEmpty ? "운동" : parts).font(.pg(size: 15, weight: .bold)).lineLimit(1)
            Spacer(minLength: 0)
            Text("\(volume.value)\(volume.unit)").font(.pg(size: 14, weight: .bold)).monospacedDigit()
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { Rectangle().fill(.primary.opacity(0.08)).frame(height: 1) }
    }

    /// "10.25"
    static func shortDate(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.month, .day], from: date)
        return "\(c.month ?? 0).\(c.day ?? 0)"
    }

    /// Nothing recorded yet: the way to start.
    private func firstWorkoutCard(_ message: String) -> some View {
        PGEmptyCard(message: message, action: ("첫 운동 시작", { navigator.wantsStart = true })) {
            Image("Brand/mm_apose").resizable().scaledToFit().frame(height: 72).saturation(0).opacity(0.35)
        }
    }
}
