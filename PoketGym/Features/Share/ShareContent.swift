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
            let top = best.map { "\($0.weight.formatted(.number.precision(.fractionLength(0...1))))kg x \($0.reps)" } ?? ""
            return Line(id: group.exerciseID, name: store.exercise(id: group.exerciseID)?.displayName ?? group.exerciseID,
                        detail: "\(group.sets.count)세트  \(top)", kg: group.sets.reduce(0) { $0 + $1.volume },
                        sets: DayDetailSheet.summary(group.sets))
        }
        if let awards {
            stickers = awards.map { ShareSticker(imageName: $0.sticker.imageName, caption: "\($0.phrase)만큼 들었어요!") }
        } else {
            // A past workout: the stickers saved with it, counted against that workout's total.
            let kg = session.volume
            stickers = (store.reviews[session.id]?.stickerIDs ?? []).compactMap { StickerCatalog.byID[$0] }.map {
                ShareSticker(imageName: $0.imageName, caption: "\($0.nameKo) \(max(1, Int(kg / $0.kg)).formatted())\($0.counter)만큼 들었어요!")
            }
        }
        levels = MuscleIntensity.levels(loads: MuscleLoadCalculator().load(for: [session]))
        self.recordText = recordText
    }

    /// Everything so far: totals, most-trained exercises and the last 30 days of muscle work.
    @MainActor
    init(summaryOf store: WorkoutStore) {
        let sessions = store.sessions
        let days = Set(sessions.map { Calendar.current.startOfDay(for: $0.date) }).count
        dateText = "\(Date.now.formatted(Date.FormatStyle().year().month().day().locale(Locale(identifier: "ko_KR"))))까지"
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
        lines = counts.sorted { $0.value > $1.value }.prefix(5).map { id, count in
            Line(id: id, name: store.exercise(id: id)?.displayName ?? id, detail: "\(count)세트",
                 kg: sessions.flatMap(\.sets).filter { $0.exerciseID == id }.reduce(0) { $0 + $1.volume })
        }
        // Every sticker collected so far, each counted against everything lifted so far.
        let lifetime = store.lifetimeTotalKg
        stickers = StickerCatalog.all.filter { store.ownedStickerIDs.contains($0.id) }.map {
            ShareSticker(imageName: $0.imageName, caption: "\($0.nameKo) \(max(1, Int(lifetime / $0.kg)).formatted())\($0.counter)만큼 들었어요!")
        }
        let recent = sessions.filter { $0.date > .now.addingTimeInterval(-30 * 86_400) }
        levels = MuscleIntensity.levels(loads: MuscleLoadCalculator().load(for: recent))
        recordText = nil
    }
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
