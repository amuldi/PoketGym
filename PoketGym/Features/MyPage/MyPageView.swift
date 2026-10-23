import SwiftUI

enum MyRoute: Hashable {
    case settings, theme, library, physical, strength, stickers, titles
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
            default: return nil
            }
        }
        #else
        return []
        #endif
    }

    @State private var sharing = false
    @AppStorage(StickerTitles.featuredKey) private var featuredID = ""

    var body: some View {
        NavigationStack(path: Binding(get: { navigator.myPath }, set: { navigator.myPath = $0 })) {
            PGScreen(title: "MY PAGE", trailing: {
                NavigationLink(value: MyRoute.settings) { PGIconButtonLabel(systemName: "gearshape.fill") }
                    .buttonStyle(.plain)
                    .accessibilityLabel("설정")
                    .accessibilityIdentifier("mypage.settings")
            }) {
                statsCard
                physicalCard
                strengthCard
                stickerCard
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
    }

    // MARK: Stats

    private var statsCard: some View {
        let month = Calendar.current.dateInterval(of: .month, for: .now)
        let thisMonth = store.sessions.filter { month?.contains($0.date) ?? false }
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 0) {
                stat("이번 달", "\(thisMonth.count)", "회")
                stat("총 운동", "\(store.sessions.count)", "회")
                stat("누적 무게", WeightUnit.current.big(store.lifetimeTotalKg).value, WeightUnit.current.big(store.lifetimeTotalKg).unit)
            }
            .accessibilityElement(children: .combine)
            // Sharing the totals sits under the totals, not as a second icon next to settings.
            if !store.sessions.isEmpty {
                Button { sharing = true } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.up").font(.pg(size: 12, weight: .bold))
                        Text("누적 기록 카드 만들기").font(.pg(size: 12, weight: .semibold))
                        Spacer(minLength: 0)
                        PGChevron()
                    }
                    .muted()
                    .frame(minHeight: 28)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .overlay(alignment: .top) { Divider().overlay(.primary.opacity(0.1)).offset(y: -6) }
                .accessibilityIdentifier("mypage.share")
            }
        }
        .pgCard()
    }

    private func stat(_ title: String, _ value: String, _ unit: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.pg(size: 12, weight: .bold)).muted()
            PGNumber(value: value, unit: unit, size: 24)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Physical

    /// Medal figure on the left; score, grade, progress to the next grade and the two halves of the
    /// score (body fat and muscle) on the right. Same header as the strength card.
    private var physicalCard: some View {
        NavigationLink(value: MyRoute.physical) {
            VStack(alignment: .leading, spacing: PGMetric.gap) {
                PGSectionHeader(title: "피지컬", more: true)
                if let a = store.physicalAssessment {
                    let next = PhysicalGrade.allCases.first { $0 > a.grade }
                    HStack(alignment: .center, spacing: 16) {
                        Image(a.grade.imageName).resizable().scaledToFit().frame(width: 78, height: 112)
                        VStack(alignment: .leading, spacing: 9) {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                PGNumber(value: "\(a.score)", unit: "점", size: 40)
                                Text(a.grade.displayName).font(.pg(size: 13, weight: .black)).lineLimit(1).fixedSize()
                                    .padding(.horizontal, 12).padding(.vertical, 5)
                                    .foregroundStyle(theme.onAccent).background(theme.accentColor, in: Capsule())
                            }
                            if let next {
                                let floor = Double(a.grade.minScore), goal = Double(next.minScore)
                                PGMeter(title: "\(next.displayName)까지", value: "\(next.minScore - a.score)점",
                                        fraction: (Double(a.score) - floor) / max(goal - floor, 1))
                            }
                            // The two measurements as plain numbers; a bar here only raised the question of what it measures.
                            MetaLine(["체지방 \(a.composition.bodyFatPercent.formatted(.number.precision(.fractionLength(1))))%",
                                      "FFMI \(a.composition.ffmi.formatted(.number.precision(.fractionLength(1))))"])
                        }
                    }
                } else {
                    HStack(spacing: 16) {
                        Image("Brand/silhouette").resizable().scaledToFit().frame(width: 78, height: 112).opacity(0.25)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("측정하면 메달이 생겨요").font(PGFont.bodyBold)
                            Text("키, 체중, 체지방률로 점수를 매겨요").font(.pg(size: 12)).muted()
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
            .pgCard()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("mypage.physical")
    }

    // MARK: Strength

    @ViewBuilder
    private var strengthCard: some View {
        let parts = store.strengthByPart
        NavigationLink(value: store.bodyCompositions.isEmpty ? MyRoute.physical : .strength) {
            VStack(alignment: .leading, spacing: PGMetric.gap) {
                PGSectionHeader(title: "스트렝스", more: true)
                if let overall = store.overallStrengthLevel {
                    HStack(spacing: 16) {
                        VStack(spacing: 4) {
                            Image(overall.plateImageName).resizable().scaledToFit().frame(width: 74, height: 74)
                                .shadow(color: .black.opacity(0.3), radius: 5, y: 3)
                            Text(overall.displayName).font(PGFont.display(18))
                            Text("종합").font(.pg(size: 10)).muted()
                        }
                        VStack(spacing: 9) {
                            ForEach(StrengthPart.allCases) { part in
                                partRow(part, level: parts.first { $0.part == part }?.assessment.level)
                            }
                        }
                    }
                } else {
                    Text(store.bodyCompositions.isEmpty ? "체중과 성별을 입력하면 계산돼요" : "벤치프레스, 스쿼트 같은 운동을 기록하면 나와요")
                        .font(PGFont.bodyBold)
                }
            }
            .pgCard()
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("mypage.strength")
    }

    private func partRow(_ part: StrengthPart, level: StrengthLevel?) -> some View {
        HStack(spacing: 8) {
            Text(part.displayName).font(.pg(size: 12, weight: .bold)).frame(width: 34, alignment: .leading)
            HStack(spacing: 3) {
                ForEach(StrengthLevel.allCases, id: \.self) { l in
                    Capsule().fill((level.map { l <= $0 } ?? false) ? theme.cardBar : Color.primary.opacity(0.16)).frame(height: 7)
                }
            }
            Text(level?.displayName ?? "-").font(.pg(size: 11)).muted().frame(width: 30, alignment: .trailing)
        }
    }

    // MARK: Stickers and titles

    /// The sticker book with the newest stickers, and the titles they earned underneath.
    private var stickerCard: some View {
        let progress = store.stickerBook.progress(owned: store.ownedStickerIDs)
        let recent = store.recentStickers(limit: 4)
        let earned = store.earnedTitles
        return VStack(alignment: .leading, spacing: PGMetric.gap) {
            NavigationLink(value: MyRoute.stickers) {
                VStack(alignment: .leading, spacing: PGMetric.gap) {
                    PGSectionHeader(title: "스티커 도감", detail: "\(progress.owned) / \(progress.total.formatted())", more: true)
                    if recent.isEmpty {
                        Image("Brand/silhouette").resizable().scaledToFit().frame(height: 58).opacity(0.18).frame(maxWidth: .infinity)
                    } else {
                        // Same-size tiles, so stickers of every shape line up.
                        HStack(spacing: 8) {
                            ForEach(recent) { sticker in
                                StickerImage(sticker: sticker).padding(8)
                                    .frame(maxWidth: .infinity).frame(height: 72)
                                    .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
                                    .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
                            }
                            ForEach(recent.count..<4, id: \.self) { _ in Color.clear.frame(maxWidth: .infinity, maxHeight: 72) }
                        }
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("mypage.stickers")
            NavigationLink(value: MyRoute.titles) {
                HStack(spacing: 8) {
                    Text("칭호").font(.pg(size: 12, weight: .bold)).muted()
                    if earned.isEmpty {
                        Text("스티커를 모으면 받아요").font(.pg(size: 12)).muted()
                    } else {
                        let featured = StickerTitles.featured(id: featuredID, earned: earned)
                        let others = earned.filter { $0.id != featured?.id }.suffix(2).reversed().map(\.name)
                        ChipFlow(items: ([featured?.name].compactMap { $0 }) + others, highlight: featured?.name)
                    }
                    Spacer(minLength: 0)
                    Text("\(earned.count) / \(StickerTitles.all().count)").font(.pg(size: 12, weight: .bold)).monospacedDigit().muted()
                    PGChevron()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("mypage.titles")
        }
        .pgCard()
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
