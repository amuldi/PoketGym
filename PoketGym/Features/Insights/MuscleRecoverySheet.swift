import SwiftUI

/// One row of the recovery map opened up: how recovered, when it was last worked, how long until it
/// is recovered, how many sets it got this week, and the recent exercises that used it.
struct MuscleRecoverySheet: View {
    @Environment(\.theme) private var theme
    let group: RecoveryMapCard.Group
    let store: WorkoutStore

    var body: some View {
        let muscles = Set(group.members.map(\.muscle))
        let last = group.members.compactMap(\.lastStimulus).max()
        let hours = RecoveryEstimator().hoursUntilRecovered(from: group.readiness)
        let used = Self.recentExercises(using: muscles, sessions: store.sessions, now: .now)
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(group.names).font(PGFont.question).lineLimit(2)
                Spacer(minLength: 8)
                PGNumber(value: "\(Int((group.readiness * 100).rounded()))", unit: "%", size: 30)
            }
            PGBlockBar(fraction: group.readiness, color: Color(hex: group.status.hex))
            VStack(spacing: 0) {
                if let last { row("마지막 운동", last.formatted(.ko.month().day().weekday(.wide))) }
                row("다 회복까지", hours < 1 ? "회복됐어요" : "약 \(Int(hours.rounded()))시간")
                row("최근 7일 세트", "\(Self.setCount(using: muscles, sessions: store.sessions, now: .now))세트")
            }
            if !used.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    Text("이 부위를 쓴 종목").font(.pg(size: 12, weight: .bold)).muted().padding(.bottom, 4)
                    ForEach(used, id: \.exerciseID) { item in
                        row(store.exercise(id: item.exerciseID)?.displayName ?? item.exerciseID,
                            "\(item.top.weight.kgText) × \(item.top.reps)")
                    }
                }
            }
            Text("운동 기록으로 계산한 추정치예요").font(.pg(size: 11)).muted()
        }
        .padding(.horizontal, PGMetric.screenPadding).padding(.top, 24).padding(.bottom, 12)
        .frame(maxHeight: .infinity, alignment: .top)
        .foregroundStyle(theme.cardText)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(theme.cardColor)
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(.pg(size: 14)).lineLimit(1)
            Spacer(minLength: 8)
            Text(value).font(.pg(size: 14, weight: .bold)).monospacedDigit().lineLimit(1)
        }
        .padding(.vertical, 9)
        .overlay(alignment: .top) { Divider().overlay(.primary.opacity(0.1)) }
        .accessibilityElement(children: .combine)
    }

    /// An exercise counts for a muscle when that muscle is one of its two main ones.
    private static func uses(_ exerciseID: String, _ muscles: Set<Muscle>) -> Bool {
        guard let exercise = ExerciseLibrary.byID[exerciseID] else { return false }
        return exercise.mainMuscles(2).contains(where: muscles.contains)
    }

    /// Working sets in the last seven days on exercises that mainly use these muscles.
    static func setCount(using muscles: Set<Muscle>, sessions: [WorkoutSession], now: Date) -> Int {
        let start = now.addingTimeInterval(-7 * 86_400)
        return sessions.flatMap(\.sets).filter { !$0.isWarmup && $0.date >= start && $0.date <= now && uses($0.exerciseID, muscles) }.count
    }

    /// Up to three exercises that used these muscles in the last four weeks, latest first, each with
    /// its heaviest set from the latest session that had it.
    static func recentExercises(using muscles: Set<Muscle>, sessions: [WorkoutSession], now: Date) -> [(exerciseID: String, top: WorkoutSet)] {
        let start = now.addingTimeInterval(-28 * 86_400)
        var seen = Set<String>()
        var result: [(exerciseID: String, top: WorkoutSet)] = []
        for session in sessions.filter({ $0.date >= start && $0.date <= now }).sorted(by: { $0.date > $1.date }) {
            let working = session.sets.filter { !$0.isWarmup }
            for id in working.map(\.exerciseID) where !seen.contains(id) && uses(id, muscles) {
                seen.insert(id)
                if let top = working.filter({ $0.exerciseID == id }).max(by: { ($0.weight, $0.reps) < ($1.weight, $1.reps) }) {
                    result.append((id, top))
                }
            }
            if result.count >= 3 { break }
        }
        return Array(result.prefix(3))
    }
}
