import SwiftUI

/// A sticker as it appears on a card: the picture, how many of it the weight equals, and the
/// one-line caption ("아프리카코끼리 1마리만큼 들었어요").
struct ShareSticker: Identifiable, Hashable {
    let imageName: String
    let caption: String
    var name = ""
    var count = 1
    var counter = ""
    /// "약 6톤": what one of it weighs.
    var weightNote = ""
    var id: String { imageName }

    /// "한 마리를": the count in native Korean with the right object particle.
    var countWords: String { "\(Self.native(count)) \(counter)\(Self.objectParticle(after: counter))" }

    /// 1...20 read as 한, 두, 세 ... 스무; bigger counts stay digits.
    static func native(_ n: Int) -> String {
        let ones = ["", "한", "두", "세", "네", "다섯", "여섯", "일곱", "여덟", "아홉"]
        switch n {
        case 1...9: return ones[n]
        case 10: return "열"
        case 11...19: return "열" + ones[n - 10]
        case 20: return "스무"
        default: return n.formatted()
        }
    }

    /// 을 after a final consonant, 를 after a vowel.
    static func objectParticle(after word: String) -> String {
        guard let scalar = word.unicodeScalars.last, (0xAC00...0xD7A3).contains(scalar.value) else { return "를" }
        return (scalar.value - 0xAC00) % 28 == 0 ? "를" : "을"
    }
}

/// Everything a share card can show: one workout, or everything done so far.
struct ShareContent {
    struct Line: Identifiable {
        let id: String
        let name: String
        /// Volume of this exercise.
        var kg: Double = 0
        /// The heaviest set, "80×5" ("BW×10" without added weight).
        var best = ""
        /// Reps of the heaviest set, for cards with weights hidden.
        var bestReps = 0
        /// Every working set, "60kg × 10".
        var sets: [String] = []
        /// Every working set without the weight, "10회".
        var reps: [String] = []
        var e1RM: Double?
        var level: StrengthLevel?
        /// The muscles this exercise works, for the small body next to it.
        var muscles: [Muscle: MuscleIntensity] = [:]
        var isRecord = false
    }

    let isSummary: Bool
    let date: Date
    /// "2026.10.31"
    let dotDate: String
    /// "10.31"
    let monthDay: String
    /// "2026-10-31 (SAT)"
    let receiptDate: String
    /// "19:02"; nil when the workout was logged in one go.
    let startClock: String?
    /// How many workouts this one is (or how many in total).
    let issue: Int
    let minutes: Int?
    let setCount: Int
    let volumeKg: Double
    /// "가슴·삼두", from the muscles that did the most work.
    let dayTitle: String
    /// "CHEST DAY"
    let dayTag: String
    let lines: [Line]
    let stickers: [ShareSticker]
    let recordText: String?

    /// "Chest Day", written by hand on the signature card.
    var signature: String { dayTag.capitalized }
    /// "chest day, done." on the polaroid.
    var polaroidCaption: String { isSummary ? "so far, so good." : "\(dayTag.lowercased()), done." }
    /// "0087 2026 1031 1902" under the receipt barcode.
    var receiptCode: String {
        let digits = dotDate.filter(\.isNumber)
        return "\(String(format: "%04d", issue % 10_000)) \(digits.prefix(4)) \(digits.suffix(4)) \(startClock?.filter(\.isNumber) ?? "0000")"
    }

    /// One finished workout, with the stickers it earned.
    @MainActor
    init(session: WorkoutSession, store: WorkoutStore, awards: [StickerAward]? = nil, recordText: String? = nil) {
        let minutes = max(Int((session.sets.last?.date.timeIntervalSince(session.date) ?? 0) / 60), 0)
        isSummary = false
        date = session.date
        (dotDate, monthDay, receiptDate) = Self.dates(session.date)
        // A workout logged in one go has no real duration; leave time off rather than show 0분.
        self.minutes = minutes > 0 ? minutes : nil
        startClock = minutes > 0 ? Self.clock(session.date) : nil
        issue = store.sessions.filter { $0.date <= session.date }.count
        setCount = session.sets.count
        volumeKg = session.volume
        let rows = Self.muscleRows(session.sets, store: store)
        dayTitle = Self.title(rows) ?? "오늘의 운동"
        dayTag = Self.tag(rows.first?.muscle)
        lines = WorkoutStore.groupedByExercise(session.sets).map { group in
            let name = store.exercise(id: group.exerciseID)?.displayName ?? group.exerciseID
            return Self.line(id: group.exerciseID, name: name, sets: group.sets, store: store,
                             isRecord: recordText?.hasPrefix(name + " ") ?? false)
        }
        let earned = (awards?.map(\.sticker) ?? (store.reviews[session.id]?.stickerIDs ?? []).compactMap { StickerCatalog.byID[$0] })
        let owned = StickerCatalog.all.filter { store.ownedStickerIDs.contains($0.id) }
        stickers = Self.cardStickers(preferred: earned, fallback: owned, kg: session.volume)
        self.recordText = recordText
    }

    /// Everything so far: totals and the most-trained exercises.
    @MainActor
    init(summaryOf store: WorkoutStore) {
        let sessions = store.sessions
        isSummary = true
        date = .now
        (dotDate, monthDay, receiptDate) = Self.dates(.now)
        startClock = nil
        minutes = nil
        issue = sessions.count
        setCount = sessions.reduce(0) { $0 + $1.sets.count }
        volumeKg = store.lifetimeTotalKg
        dayTitle = "지금까지"
        dayTag = "ALL TIME"
        let all = sessions.flatMap(\.sets)
        let counts = Dictionary(grouping: all, by: \.exerciseID).mapValues(\.count)
        lines = counts.sorted { $0.value > $1.value }.prefix(5).map { id, count in
            var line = Self.line(id: id, name: store.exercise(id: id)?.displayName ?? id,
                                 sets: all.filter { $0.exerciseID == id }, store: store, isRecord: false)
            line.sets = ["\(count)세트"]
            line.reps = line.sets
            return line
        }
        // Stickers collected so far that make a readable comparison with everything lifted so far.
        let owned = StickerCatalog.all.filter { store.ownedStickerIDs.contains($0.id) }
        stickers = Self.cardStickers(preferred: [], fallback: owned, kg: store.lifetimeTotalKg)
        recordText = nil
    }

    /// Up to two stickers whose comparison reads naturally on a card: the weight equals 1 to 20 of
    /// them ("아프리카코끼리 1마리만큼"), never "인어 127마리". Earned stickers come first; when none of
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
            ShareSticker(imageName: sticker.imageName, caption: "\(sticker.nameKo) \(count.formatted())\(sticker.counter)만큼 들었어요",
                         name: sticker.nameKo, count: count, counter: sticker.counter, weightNote: sticker.weightNote)
        }
    }

    /// Above this many, "N마리만큼" stops meaning anything.
    static let maxCount = 20

    // MARK: Pieces

    private struct MuscleRow {
        let muscle: Muscle
        let share: Double
    }

    /// One exercise as the cards list it: every set, the heaviest one, its e1RM and strength level.
    @MainActor
    private static func line(id: String, name: String, sets: [WorkoutSet], store: WorkoutStore, isRecord: Bool) -> Line {
        let working = sets.filter { !$0.isWarmup }
        let unit = WeightUnit.current
        let heaviest = working.max { ($0.weight, $0.reps) < ($1.weight, $1.reps) }
        let e1RM = working.compactMap { OneRepMax.epley(weight: $0.weight, reps: $0.reps) }.max()
        let level = e1RM.flatMap { value in
            store.bodyCompositions.first.flatMap {
                StrengthStandards.assess(exerciseID: id, e1RM: value, bodyweightKg: $0.weightKg, sex: $0.sex)?.level
            }
        }
        var muscles: [Muscle: MuscleIntensity] = [:]
        for part in store.exercise(id: id)?.contributions ?? [] where part.weight > 0 {
            muscles[part.muscle] = part.weight >= 0.5 ? .high : .low
        }
        return Line(id: id, name: name, kg: working.reduce(0) { $0 + $1.volume },
                    best: heaviest.map { "\($0.weight > 0 ? unit.number($0.weight) : "BW")×\($0.reps)" } ?? "",
                    bestReps: heaviest?.reps ?? 0,
                    sets: working.map { $0.weight > 0 ? "\(unit.number($0.weight))\(unit.symbol) × \($0.reps)" : "\($0.reps)회" },
                    reps: working.map { "\($0.reps)회" },
                    e1RM: e1RM, level: level, muscles: muscles, isRecord: isRecord)
    }

    private static func dates(_ date: Date) -> (String, String, String) {
        let posix = Locale(identifier: "en_US_POSIX")
        func format(_ pattern: String) -> String {
            let f = DateFormatter()
            f.locale = posix
            f.dateFormat = pattern
            return f.string(from: date)
        }
        return (format("yyyy.MM.dd"), format("M.dd"), "\(format("yyyy-MM-dd")) (\(format("EEE").uppercased()))")
    }

    private static func clock(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }

    /// Muscles ranked by how much work landed on them.
    @MainActor
    private static func muscleRows(_ sets: [WorkoutSet], store: WorkoutStore) -> [MuscleRow] {
        var score: [Muscle: Double] = [:]
        for set in sets where !set.isWarmup {
            for part in store.exercise(id: set.exerciseID)?.contributions ?? [] {
                score[part.muscle, default: 0] += part.weight
            }
        }
        let top = score.values.max() ?? 0
        guard top > 0 else { return [] }
        return score.sorted { $0.value > $1.value }.prefix(3).map { MuscleRow(muscle: $0.key, share: $0.value / top) }
    }

    /// "가슴·삼두": the busiest muscle, plus the next one when it did a fair share too.
    private static func title(_ rows: [MuscleRow]) -> String? {
        guard let first = rows.first else { return nil }
        let names = [first] + rows.dropFirst().prefix(1).filter { $0.share >= 0.4 }
        return names.map(\.muscle.displayName).joined(separator: "·")
    }

    private static func tag(_ muscle: Muscle?) -> String {
        switch muscle {
        case .chest: "CHEST DAY"
        case .back: "BACK DAY"
        case .shoulder: "SHOULDER DAY"
        case .biceps, .triceps: "ARM DAY"
        case .abs: "CORE DAY"
        case .glute, .quadriceps, .hamstring, .calf: "LEG DAY"
        case nil: "WORKOUT"
        }
    }
}

extension Sticker {
    /// Every sticker is our own generated art with no brands or people, so all of them may be shared.
    var isShareable: Bool { true }
}

/// One movable element on the card. Position is the element center as a fraction of the canvas.
struct ShareItem: Identifiable, Equatable {
    enum Kind: Equatable {
        case sticker(ShareSticker)
        case topDate
        case stickerHeadline, volumeScript
        case signature, statsLine
        case receipt, polaroid
        case recordSummary, recordList

        var title: String {
            switch self {
            case .sticker: "스티커"
            case .topDate: "날짜"
            case .stickerHeadline: "제목"
            case .volumeScript: "무게"
            case .signature: "운동 이름"
            case .statsLine: "기록 줄"
            case .receipt: "영수증"
            case .polaroid: "폴라로이드"
            case .recordSummary: "요약 숫자"
            case .recordList: "운동 기록"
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

/// Dark gradients at the top and bottom of the photo so the date and the records stay readable.
struct ShareShade: Equatable {
    /// Height in design points of a 360x640 card, and the darkest opacity at the edge.
    var top: (height: CGFloat, alpha: Double) = (0, 0)
    var bottom: (height: CGFloat, alpha: Double) = (0, 0)

    static func == (a: Self, b: Self) -> Bool {
        a.top.height == b.top.height && a.top.alpha == b.top.alpha && a.bottom.height == b.bottom.height && a.bottom.alpha == b.bottom.alpha
    }
}

/// The look shared by every element: text color, the background when there is no photo, the
/// shade over a photo, and whether weights are left off.
struct ShareStyle: Equatable {
    var darkText = false
    /// How dark the shade over a photo is, 0...0.8, so white text stays readable.
    var dim = 0.0
    /// Card color when there is no photo.
    var fill = ShareTemplate.ink
    var shade = ShareShade()
    /// The polaroid card shows the photo blurred behind the print.
    var blurPhoto = false
    /// Beginners often skip sharing when the number looks small; this leaves every total weight off.
    var hideWeight = false

    var ink: Color { darkText ? ShareTemplate.ink : ShareTemplate.paper }
    /// Secondary text: the same ink, quieter.
    var muted: Color { ink.opacity(darkText ? 0.72 : 0.62) }
}

/// Ready-made card designs. Each places its pieces; everything stays movable afterwards.
enum ShareTemplate: String, CaseIterable, Identifiable {
    case elephant = "코끼리", signature = "사인", receipt = "영수증", polaroid = "폴라로이드", record = "기록"
    var id: String { rawValue }

    static let ink = Color(hex: 0x0D0D0E)
    static let paper = Color(hex: 0xF4F4F2)

    /// Every card is built around the user's photo; this is the look before one is added, and the
    /// gradients that keep text readable on top of it.
    var style: ShareStyle {
        var style = ShareStyle(fill: Color(hex: 0x1B1917))
        switch self {
        case .elephant: style.shade = ShareShade(top: (260, 0.5), bottom: (240, 0.6))
        case .signature: style.shade = ShareShade(top: (170, 0.3), bottom: (260, 0.6))
        case .receipt: style.shade = ShareShade(top: (170, 0.35))
        case .polaroid: style.blurPhoto = true; style.dim = 0.35
        case .record: style.shade = ShareShade(top: (420, 0.58), bottom: (120, 0.35))
        }
        return style
    }

    /// The polaroid holds the photo inside its frame, so it draws its own empty slot.
    var showsPhotoHint: Bool { self != .polaroid }

    func items(stickers: [ShareSticker]) -> [ShareItem] {
        func item(_ kind: ShareItem.Kind, _ x: CGFloat, _ y: CGFloat, scale: CGFloat = 1, angle: Double = 0) -> ShareItem {
            ShareItem(kind: kind, position: CGPoint(x: x, y: y), scale: scale, angle: angle)
        }
        func sticker(_ x: CGFloat, _ y: CGFloat, scale: CGFloat, angle: Double) -> ShareItem? {
            stickers.first.map { item(.sticker($0), x, y, scale: scale, angle: angle) }
        }
        let date = item(.topDate, 0.5, 0.073)
        switch self {
        case .elephant:
            // The arrow stops short of the sticker: script on the left, sticker clear of its tip.
            return [date, item(.stickerHeadline, 0.5, 0.5), item(.volumeScript, 0.31, 0.73),
                    sticker(0.81, 0.69, scale: 0.82, angle: -23)].compactMap { $0 }
        case .signature:
            return [date, sticker(0.214, 0.722, scale: 0.36, angle: 12), item(.signature, 0.5, 0.78),
                    item(.statsLine, 0.5, 0.867)].compactMap { $0 }
        case .receipt:
            return [date, item(.receipt, 0.733, 0.665, angle: -2)]
        case .polaroid:
            return [item(.polaroid, 0.5, 0.456, angle: -3), sticker(0.844, 0.559, scale: 0.41, angle: 12)].compactMap { $0 }
        case .record:
            return [date, item(.recordSummary, 0.5, 0.134), item(.recordList, 0.5, 0.433)]
        }
    }
}
