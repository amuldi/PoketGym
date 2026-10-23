import SwiftUI

/// A sticker as it appears on a card: the picture and its one-line caption ("아프리카코끼리 1마리만큼 들었어요").
struct ShareSticker: Identifiable, Hashable {
    let imageName: String
    let caption: String
    var id: String { imageName }
}

/// Everything a share card can show: one workout, or everything done so far.
struct ShareContent {
    struct Line: Identifiable {
        let id: String
        let name: String
        let detail: String
        /// Volume of this exercise, for the receipt.
        var kg: Double = 0
        /// Every set of the exercise, "100kg  5 5 5" or "60x8  65x6".
        var sets: String = ""
    }

    struct Stat: Identifiable {
        let title: String
        let value: String
        let unit: String?
        var id: String { title }
    }

    let dateText: String
    /// "오늘의 운동" or "지금까지의 기록"; the card's title line.
    let headline: String
    /// How many workouts this one is (or how many in total), for the magazine issue number.
    let issue: Int
    let minutes: Int?
    /// True for the everything-so-far card.
    let isSummary: Bool
    let exerciseCount: Int
    let setCount: Int
    let volumeLabel: String
    let volumeKg: Double
    let stats: [Stat]
    let linesTitle: String
    let lines: [Line]
    let stickers: [ShareSticker]
    let levels: [Muscle: MuscleIntensity]
    let recordText: String?

    /// One finished workout, with the stickers it earned.
    @MainActor
    init(session: WorkoutSession, store: WorkoutStore, awards: [StickerAward]? = nil, recordText: String? = nil) {
        let minutes = max(Int((session.sets.last?.date.timeIntervalSince(session.date) ?? 0) / 60), 0)
        dateText = session.date.formatted(Date.FormatStyle().month().day().weekday(.wide).locale(Locale(identifier: "ko_KR")))
        headline = "오늘의 운동"
        issue = store.sessions.filter { $0.date <= session.date }.count
        // A workout logged in one go has no real duration; leave time off rather than show 0분.
        self.minutes = minutes > 0 ? minutes : nil
        isSummary = false
        setCount = session.sets.count
        volumeLabel = "오늘 든 무게"
        volumeKg = session.volume
        let groups = WorkoutStore.groupedByExercise(session.sets)
        stats = [Stat(title: "시간", value: "\(minutes)", unit: "분"), Stat(title: "세트", value: "\(session.sets.count)", unit: nil),
                 Stat(title: "종목", value: "\(groups.count)", unit: nil)]
        linesTitle = "오늘 한 운동"
        exerciseCount = groups.count
        lines = groups.map { group in
            let best = group.sets.max { $0.weight < $1.weight }
            let top = best.map { "\($0.weight.kgText) x \($0.reps)" } ?? ""
            return Line(id: group.exerciseID, name: store.exercise(id: group.exerciseID)?.displayName ?? group.exerciseID,
                        detail: "\(group.sets.count)세트  \(top)", kg: group.sets.reduce(0) { $0 + $1.volume },
                        sets: DayDetailSheet.summary(group.sets))
        }
        let earned = (awards?.map(\.sticker) ?? (store.reviews[session.id]?.stickerIDs ?? []).compactMap { StickerCatalog.byID[$0] })
        let owned = StickerCatalog.all.filter { store.ownedStickerIDs.contains($0.id) }
        stickers = Self.cardStickers(preferred: earned, fallback: owned, kg: session.volume)
        levels = MuscleIntensity.levels(loads: MuscleLoadCalculator().load(for: [session]))
        self.recordText = recordText
    }

    /// Everything so far: totals, most-trained exercises and the last 30 days of muscle work.
    @MainActor
    init(summaryOf store: WorkoutStore) {
        let sessions = store.sessions
        let days = Set(sessions.map { Calendar.current.startOfDay(for: $0.date) }).count
        dateText = "\(Date.now.formatted(Date.FormatStyle().month().day().locale(Locale(identifier: "ko_KR"))))까지"
        headline = "지금까지의 기록"
        issue = sessions.count
        minutes = nil
        isSummary = true
        setCount = sessions.reduce(0) { $0 + $1.sets.count }
        volumeLabel = "지금까지 든 무게"
        volumeKg = store.lifetimeTotalKg
        stats = [Stat(title: "운동", value: "\(sessions.count)", unit: "회"), Stat(title: "운동한 날", value: "\(days)", unit: "일"),
                 Stat(title: "세트", value: sessions.reduce(0) { $0 + $1.sets.count }.formatted(), unit: nil)]
        linesTitle = "많이 한 운동"
        exerciseCount = Set(sessions.flatMap(\.sets).map(\.exerciseID)).count
        let counts = Dictionary(grouping: sessions.flatMap(\.sets), by: \.exerciseID).mapValues(\.count)
        lines = counts.sorted { $0.value > $1.value }.prefix(4).map { id, count in
            Line(id: id, name: store.exercise(id: id)?.displayName ?? id, detail: "\(count)세트",
                 kg: sessions.flatMap(\.sets).filter { $0.exerciseID == id }.reduce(0) { $0 + $1.volume })
        }
        // Stickers collected so far that make a readable comparison with everything lifted so far.
        let owned = StickerCatalog.all.filter { store.ownedStickerIDs.contains($0.id) }
        stickers = Self.cardStickers(preferred: [], fallback: owned, kg: store.lifetimeTotalKg)
        let recent = sessions.filter { $0.date > .now.addingTimeInterval(-30 * 86_400) }
        levels = MuscleIntensity.levels(loads: MuscleLoadCalculator().load(for: recent))
        recordText = nil
    }

    /// Up to two stickers whose comparison reads naturally on a card: the weight equals 1 to 20 of
    /// them ("아프리카코끼리 1마리만큼"), never "인어 127마리". Stickers that can't go on a shared image
    /// (brand cars, paintings with nudity) are left out. Earned stickers come first; when none of
    /// them fit, any owned sticker that fits is used.
    static func cardStickers(preferred: [Sticker], fallback: [Sticker], kg: Double) -> [ShareSticker] {
        func fitting(_ list: [Sticker]) -> [(Sticker, Int)] {
            list.filter(\.isShareable)
                .map { ($0, Int(kg / $0.kg)) }
                .filter { (1...maxCount).contains($0.1) }
                .sorted { $0.1 < $1.1 }
        }
        let picked = fitting(preferred).isEmpty ? fitting(fallback) : fitting(preferred)
        var seen = Set<String>()
        return picked.filter { seen.insert($0.0.id).inserted }.prefix(2).map { sticker, count in
            ShareSticker(imageName: sticker.imageName, caption: "\(sticker.nameKo) \(count.formatted())\(sticker.counter)만큼 들었어요")
        }
    }

    /// Above this many, "N마리만큼" stops meaning anything.
    static let maxCount = 20
}

extension Sticker {
    /// Stickers kept off shared images: brand cars, and paintings that show nudity.
    static let notShareableIDs: Set<String> = ["mermaid", "siren_mythology", "lamia", "selkie"]

    var isShareable: Bool { category != .vehicle && !Self.notShareableIDs.contains(id) }
}

/// One movable element on the card. Position is the element center as a fraction of the canvas.
struct ShareItem: Identifiable, Equatable {
    enum Kind: Equatable {
        case sticker(ShareSticker)
        case volume, stats, exercises, muscles, record, date
        case statsStrip, bigNumber, receipt, masthead, coverLines, polaroid, heading, classicHeader, workoutLog

        var title: String {
            switch self {
            case .sticker: "스티커"
            case .volume: "무게"
            case .stats: "기록 숫자"
            case .exercises: "운동 목록"
            case .muscles: "근육"
            case .record: "신기록"
            case .date: "날짜"
            case .statsStrip: "기록 줄"
            case .bigNumber: "큰 숫자"
            case .receipt: "영수증"
            case .masthead: "표지 제목"
            case .coverLines: "표지 문구"
            case .polaroid: "폴라로이드"
            case .heading: "제목"
            case .classicHeader: "기록 제목"
            case .workoutLog: "운동 기록"
            }
        }
    }

    let id = UUID()
    var kind: Kind
    var position: CGPoint = CGPoint(x: 0.5, y: 0.5)
    var scale: CGFloat = 1
    var angle: Double = 0
    var opacity: Double = 1
}

/// Text is plain white or black; nothing sits on a card. The logo is always drawn by the canvas.
struct ShareStyle: Equatable {
    var darkText = false
    /// How dark the shade over a photo is, 0...0.8, so white text stays readable.
    var dim = 0.35

    var ink: Color { darkText ? Color(white: 0.07) : .white }
    /// Background when there is no photo, picked to match the text color: warm paper or deep charcoal.
    var plainBackground: LinearGradient {
        darkText
            ? LinearGradient(colors: [Color(red: 0.96, green: 0.95, blue: 0.92), Color(red: 0.9, green: 0.88, blue: 0.84)], startPoint: .top, endPoint: .bottom)
            : LinearGradient(colors: [Color(white: 0.13), Color(white: 0.04)], startPoint: .top, endPoint: .bottom)
    }
}

/// Ready-made card designs. Each places its pieces; everything stays movable afterwards.
enum ShareTemplate: String, CaseIterable, Identifiable {
    case classic = "클래식", poster = "포스터", receipt = "영수증", magazine = "매거진", muscle = "근육", polaroid = "폴라로이드"
    var id: String { rawValue }

    func items(stickers: [ShareSticker], hasRecord: Bool) -> [ShareItem] {
        func item(_ kind: ShareItem.Kind, _ x: CGFloat, _ y: CGFloat, scale: CGFloat = 1, angle: Double = 0) -> ShareItem {
            ShareItem(kind: kind, position: CGPoint(x: x, y: y), scale: scale, angle: angle)
        }
        func sticker(_ index: Int, _ x: CGFloat, _ y: CGFloat, scale: CGFloat, angle: Double) -> ShareItem? {
            stickers.indices.contains(index) ? item(.sticker(stickers[index]), x, y, scale: scale, angle: angle) : nil
        }
        switch self {
        case .classic:
            let two = stickers.count > 1
            return [item(.classicHeader, 0.5, 0.16),
                    sticker(0, two ? 0.36 : 0.5, two ? 0.355 : 0.44, scale: two ? 0.62 : 0.85, angle: -5),
                    sticker(1, 0.64, 0.485, scale: 0.6, angle: 6),
                    item(.workoutLog, 0.5, 0.775)].compactMap { $0 }
        case .poster:
            return [item(.bigNumber, 0.5, 0.2), sticker(0, 0.5, 0.56, scale: 1.05, angle: -3),
                    hasRecord ? item(.record, 0.5, 0.8) : nil].compactMap { $0 }
        case .receipt:
            return [item(.receipt, 0.5, 0.47, angle: -2), sticker(0, 0.79, 0.15, scale: 0.62, angle: 12)].compactMap { $0 }
        case .magazine:
            return [item(.masthead, 0.5, 0.1), sticker(0, 0.62, 0.48, scale: 1.15, angle: 3), item(.coverLines, 0.33, 0.75)].compactMap { $0 }
        case .muscle:
            return [item(.date, 0.5, 0.07), item(.volume, 0.5, 0.17, scale: 0.85), item(.muscles, 0.5, 0.48, scale: 1.25),
                    item(.statsStrip, 0.5, 0.83)]
        case .polaroid:
            return [item(.polaroid, 0.5, 0.45, angle: -3), sticker(0, 0.77, 0.75, scale: 0.6, angle: 10)].compactMap { $0 }
        }
    }
}
