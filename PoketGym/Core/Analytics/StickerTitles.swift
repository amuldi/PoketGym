import Foundation

struct StickerTitle: Identifiable, Hashable, Sendable {
    enum Kind: String, CaseIterable, Sendable {
        case collection, count, weekly, lifetime

        var displayName: String {
            switch self {
            case .collection: "컬렉션 완성"
            case .count: "스티커 수"
            case .weekly: "주간 무게"
            case .lifetime: "누적 무게"
            }
        }
    }

    /// What has to be true for the title to be earned.
    enum Rule: Hashable, Sendable {
        case collectionHalf(id: String)
        case collectionComplete(id: String)
        case stickerCount(Int)
        case allStickers
        case weekKg(Double)
        case lifetimeKg(Double)
    }

    let id: String
    let name: String
    let kind: Kind
    let rule: Rule
    /// How it is earned, shown under the title.
    let requirement: String
}

/// Progress the title rules are checked against.
struct TitleProgress: Sendable {
    let owned: Set<String>
    let bestWeekKg: Double
    let lifetimeKg: Double
}

/// Titles earned from stickers: completing a collection, the number owned, and the best week or
/// lifetime total lifted. Names are plain: job titles for collections, and the weight itself for
/// weight titles ("주간 20톤", "누적 100톤"), so nothing reads as male-only or as a fantasy rank.
enum StickerTitles {
    static let countTitles: [(count: Int, name: String)] = [
        (10, "수집가"), (50, "소장가"), (150, "큐레이터"), (300, "관장"), (500, "아키비스트"),
    ]
    static let completeAllTitle = "완전 소장"

    static let weekTitles: [(kg: Double, name: String)] = [
        (10_000, "주간 10톤"), (20_000, "주간 20톤"), (30_000, "주간 30톤"), (50_000, "주간 50톤"), (75_000, "주간 75톤"),
    ]

    static let lifetimeTitles: [(kg: Double, name: String)] = [
        (100_000, "누적 100톤"), (200_000, "누적 200톤"), (500_000, "누적 500톤"),
        (1_000_000, "누적 1천 톤"), (2_000_000, "누적 2천 톤"), (5_000_000, "누적 5천 톤"),
        (50_000_000, "타이타닉"), (100_000_000, "항공모함"),
    ]

    /// The title shown with the profile: the one the user picked, else the newest earned.
    static func featured(id: String, earned: [StickerTitle]) -> StickerTitle? {
        earned.first { $0.id == id } ?? earned.last
    }

    static let featuredKey = "featuredTitleID"

    /// Every title, in display order.
    static func all(collections: [StickerCollection] = StickerCollections.all,
                    totalStickers: Int = StickerCatalog.all.count) -> [StickerTitle] {
        let collectionTitles = collections.flatMap { c -> [StickerTitle] in
            let complete = StickerTitle(id: "collection.\(c.id)", name: c.title, kind: .collection,
                                        rule: .collectionComplete(id: c.id),
                                        requirement: "\(c.name) \(c.stickerIDs.count)종 완성")
            guard let halfTitle = c.halfTitle else { return [complete] }
            let half = StickerTitle(id: "half.\(c.id)", name: halfTitle, kind: .collection,
                                    rule: .collectionHalf(id: c.id),
                                    requirement: "\(c.name) \(c.halfCount)종 모으기")
            return [half, complete]
        }
        let countTitles = countTitles.map {
            StickerTitle(id: "count.\($0.count)", name: $0.name, kind: .count,
                         rule: .stickerCount($0.count), requirement: "스티커 \($0.count)종 모으기")
        } + [StickerTitle(id: "count.all", name: completeAllTitle, kind: .count,
                          rule: .allStickers, requirement: "스티커 \(totalStickers)종 모두 모으기")]
        let weekTitles = weekTitles.map {
            StickerTitle(id: "weekly.\(Int($0.kg))", name: $0.name, kind: .weekly,
                         rule: .weekKg($0.kg), requirement: "한 주(월~일)에 \(weightLabel($0.kg)) 들기")
        }
        let lifetimeTitles = lifetimeTitles.map {
            StickerTitle(id: "lifetime.\(Int($0.kg))", name: $0.name, kind: .lifetime,
                         rule: .lifetimeKg($0.kg), requirement: "누적 \(weightLabel($0.kg)) 들기")
        }
        return collectionTitles + countTitles + weekTitles + lifetimeTitles
    }

    static func earned(owned: Set<String>, bestWeekKg: Double, lifetimeKg: Double,
                       collections: [StickerCollection] = StickerCollections.all,
                       totalStickers: Int = StickerCatalog.all.count) -> [StickerTitle] {
        let progress = TitleProgress(owned: owned, bestWeekKg: bestWeekKg, lifetimeKg: lifetimeKg)
        let byID = Dictionary(collections.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return all(collections: collections, totalStickers: totalStickers).filter {
            isEarned($0.rule, progress: progress, collections: byID, totalStickers: totalStickers)
        }
    }

    private static func isEarned(_ rule: StickerTitle.Rule, progress: TitleProgress,
                                 collections: [String: StickerCollection], totalStickers: Int) -> Bool {
        switch rule {
        case .collectionHalf(let id):
            guard let c = collections[id] else { return false }
            return c.ownedCount(progress.owned) >= c.halfCount
        case .collectionComplete(let id):
            return collections[id]?.isComplete(owned: progress.owned) ?? false
        case .stickerCount(let count):
            return progress.owned.count >= count
        case .allStickers:
            return progress.owned.count >= totalStickers
        case .weekKg(let kg):
            return progress.bestWeekKg >= kg
        case .lifetimeKg(let kg):
            return progress.lifetimeKg >= kg
        }
    }

    /// How close the user is to earning `title`, 0...1, with a "4 / 10" style label.
    static func progress(of title: StickerTitle, _ progress: TitleProgress,
                         collections: [StickerCollection] = StickerCollections.all,
                         totalStickers: Int = StickerCatalog.all.count,
                         unit: WeightUnit = .current) -> (fraction: Double, label: String) {
        func ratio(_ value: Double, _ goal: Double) -> Double { goal > 0 ? min(value / goal, 1) : 0 }
        switch title.rule {
        case .collectionHalf(let id), .collectionComplete(let id):
            guard let c = collections.first(where: { $0.id == id }) else { return (0, "") }
            let owned = c.ownedCount(progress.owned)
            let goal: Int = { if case .collectionHalf = title.rule { c.halfCount } else { c.stickerIDs.count } }()
            return (ratio(Double(owned), Double(goal)), "\(min(owned, goal)) / \(goal)")
        case .stickerCount(let count):
            return (ratio(Double(progress.owned.count), Double(count)), "\(min(progress.owned.count, count)) / \(count)")
        case .allStickers:
            return (ratio(Double(progress.owned.count), Double(totalStickers)), "\(progress.owned.count) / \(totalStickers)")
        case .weekKg(let kg):
            return (ratio(progress.bestWeekKg, kg), weightProgress(progress.bestWeekKg, of: kg, unit: unit))
        case .lifetimeKg(let kg):
            return (ratio(progress.lifetimeKg, kg), weightProgress(progress.lifetimeKg, of: kg, unit: unit))
        }
    }

    /// "28.9 / 30톤" in kg; "63.7 / 66.1k lb" in pounds. Title names keep their tonnes either way.
    private static func weightProgress(_ value: Double, of goal: Double, unit: WeightUnit) -> String {
        guard unit == .lb else { return "\(tons(min(value, goal))) / \(weightLabel(goal))" }
        return "\(unit.big(min(value, goal)).value) / \(weightLabel(goal, unit: unit))"
    }

    /// Progress in the goal's unit, so both sides of "28.9 / 30톤" read the same way.
    static func tons(_ kg: Double) -> String {
        (kg / 1_000).formatted(.number.precision(.fractionLength(kg >= 100_000 ? 0 : 1)))
    }

    /// "10톤", "2,000톤" for whole tonnes, otherwise "750kg". In pounds: "22.0k lb", "1,653lb".
    static func weightLabel(_ kg: Double, unit: WeightUnit = .current) -> String {
        if unit == .lb {
            return kg >= 1_000 ? unit.big(kg).value + unit.big(kg).unit : unit.number(kg) + unit.symbol
        }
        return kg >= 1_000 && kg.truncatingRemainder(dividingBy: 1_000) == 0
            ? "\((kg / 1_000).formatted(.number.precision(.fractionLength(0))))톤"
            : "\(kg.formatted(.number.precision(.fractionLength(0))))kg"
    }
}
