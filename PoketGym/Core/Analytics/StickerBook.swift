import Foundation

struct StickerAward: Hashable, Sendable {
    let sticker: Sticker
    /// Tier the sticker belongs to.
    let tierKg: Double
    /// The weight it is compared with (heaviest set, session, week or lifetime total).
    let totalKg: Double
    let band: StickerBook.Band
    /// false when every eligible sticker was already owned (a duplicate).
    let isNew: Bool

    /// How many whole subjects the compared weight equals (rounded down, at least 1).
    var count: Int { max(1, Int(totalKg / sticker.kg)) }

    /// "아프리카코끼리 1마리", "드라구노프 저격소총 24정".
    var phrase: String { "\(sticker.nameKo) \(count.formatted())\(sticker.counter)" }
}

/// Stickers sit in the weight tier closest to their mass (log scale). Each tier belongs to one band,
/// and each band is fed by a different weight:
/// - lift: the heaviest single set weight of a session (tiers up to 200 kg: guns, swords, small animals)
/// - session: one session's total (300 kg up to 7.5 t)
/// - weekly: the Mon-Sun week total, once per weekly tier crossed (10 t up to 75 t)
/// - lifetime: the lifetime total, once per milestone tier crossed (100 t and up)
/// An award picks a random sticker not yet owned from every eligible tier in the band, so large
/// categories stay collectible; the phrase then says how many of it the weight equals.
struct StickerBook: Sendable {
    enum Band: String, CaseIterable, Sendable {
        case lift, session, weekly, lifetime

        func contains(tier: Double) -> Bool {
            switch self {
            case .lift: tier <= StickerBook.liftMaxKg
            case .session: tier > StickerBook.liftMaxKg && tier < StickerBook.weeklyThresholdKg
            case .weekly: tier >= StickerBook.weeklyThresholdKg && tier < StickerBook.milestoneThresholdKg
            case .lifetime: tier >= StickerBook.milestoneThresholdKg
            }
        }

        var displayName: String {
            switch self {
            case .lift: "한 번에 든 무게"
            case .session: "운동 1회"
            case .weekly: "주간 누적"
            case .lifetime: "평생 누적"
            }
        }
    }

    static let tiersKg: [Double] = [
        1, 2, 5, 10, 20, 30, 50, 100, 200,
        300, 500, 750, 1_000, 1_500, 2_000, 3_000, 5_000, 7_500,
        10_000, 15_000, 20_000, 30_000, 50_000, 75_000,
        100_000, 200_000, 500_000, 1_000_000, 2_000_000, 5_000_000, 10_000_000, 20_000_000, 30_000_000, 50_000_000, 100_000_000,
    ]
    static let liftMaxKg: Double = 200
    static let weeklyThresholdKg: Double = 10_000
    static let milestoneThresholdKg: Double = 100_000

    let stickers: [Sticker]
    /// Tier kg -> stickers in that tier, in book order.
    let byTier: [Double: [Sticker]]

    init(stickers: [Sticker] = StickerCatalog.all) {
        self.stickers = stickers
        self.byTier = Dictionary(grouping: Self.bookOrdered(stickers)) { Self.tier(forKg: $0.kg) }
    }

    /// Animals, dinosaurs and mythical creatures first, then everything else; catalog order within each.
    static func bookOrdered(_ stickers: [Sticker]) -> [Sticker] {
        stickers.enumerated()
            .sorted { ($0.element.category.bookRank, $0.offset) < ($1.element.category.bookRank, $1.offset) }
            .map(\.element)
    }

    static func tier(forKg kg: Double) -> Double {
        tiersKg.min { abs(log(kg / $0)) < abs(log(kg / $1)) } ?? tiersKg[0]
    }

    static func band(forTier tier: Double) -> Band {
        Band.allCases.first { $0.contains(tier: tier) } ?? .lifetime
    }

    /// Non-empty tiers of `band` at or below `valueKg`.
    func eligibleTiers(_ band: Band, upTo valueKg: Double) -> [Double] {
        Self.tiersKg.filter { band.contains(tier: $0) && $0 <= valueKg && byTier[$0] != nil }
    }

    /// Above this many, "N마리만큼" stops reading as a comparison.
    static let readableCount = 20.0

    /// Random unowned sticker from the eligible tiers of `band`, preferring ones the weight equals
    /// 20 or fewer of ("콤프소그나투스 36마리" says little); a duplicate from the highest eligible
    /// tier once all of them are owned. Nil when nothing in the band is reachable.
    func award<R: RandomNumberGenerator>(_ band: Band, valueKg: Double, owned: Set<String>, using rng: inout R) -> StickerAward? {
        let tiers = eligibleTiers(band, upTo: valueKg)
        guard let top = tiers.last else { return nil }
        let fresh = tiers.flatMap { byTier[$0] ?? [] }.filter { !owned.contains($0.id) }
        let readable = fresh.filter { $0.kg * Self.readableCount >= valueKg }
        var pool = !readable.isEmpty ? readable : (fresh.isEmpty ? byTier[top] ?? [] : fresh)
        // A single set is compared with things whose weight can be pictured; myths and dinosaurs
        // come only once those run out, so they stay collectible.
        if band == .lift, pool.contains(where: \.hasFamiliarWeight) { pool = pool.filter(\.hasFamiliarWeight) }
        guard let sticker = pool.randomElement(using: &rng) else { return nil }
        return StickerAward(sticker: sticker, tierKg: Self.tier(forKg: sticker.kg), totalKg: valueKg, band: band, isNew: !fresh.isEmpty)
    }

    func award(_ band: Band, valueKg: Double, owned: Set<String>) -> StickerAward? {
        var rng = SystemRandomNumberGenerator()
        return award(band, valueKg: valueKg, owned: owned, using: &rng)
    }

    /// Tiers of `band` crossed when a running total goes from `previousKg` to `newKg`.
    func tiersCrossed(_ band: Band, from previousKg: Double, to newKg: Double) -> [Double] {
        Self.tiersKg.filter { band.contains(tier: $0) && previousKg < $0 && $0 <= newKg && byTier[$0] != nil }
    }

    /// Next non-empty tier of `band` above `valueKg`, if any.
    func nextTier(_ band: Band, after valueKg: Double) -> Double? {
        Self.tiersKg.first { band.contains(tier: $0) && $0 > valueKg && byTier[$0] != nil }
    }

    func progress(owned: Set<String>) -> (owned: Int, total: Int) {
        (stickers.filter { owned.contains($0.id) }.count, stickers.count)
    }
}
