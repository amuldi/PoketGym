import Foundation

/// Split rotation: train the routines in order, one per workout, then rest `restDays` days and start
/// again (3-split + 1 rest: A, B, C, rest, A, ...). Driven by the workouts actually logged since the
/// rotation began, so a missed day pushes the plan back instead of skipping a routine.
struct RotationPlan: Sendable {
    let routineCount: Int
    let restDays: Int

    enum Day: Equatable, Sendable {
        /// Index into the routines.
        case train(Int)
        case rest
    }

    /// The plan for each of `count` days starting today.
    /// - Parameter workoutDays: start-of-day dates with a logged workout since the rotation began, oldest first.
    func days(workoutDays: [Date], count: Int, today: Date = .now, calendar: Calendar = .current) -> [Day] {
        guard routineCount > 0 else { return Array(repeating: .rest, count: count) }
        let start = calendar.startOfDay(for: today)
        let done = workoutDays.count
        var out: [Day] = []
        // Today's state.
        var next: Int
        var restLeft = 0
        if let last = workoutDays.last, calendar.isDate(last, inSameDayAs: start) {
            out.append(.train((done - 1) % routineCount))
            next = done % routineCount
            if next == 0 { restLeft = restDays }
        } else {
            next = done % routineCount
            if next == 0, done > 0, let last = workoutDays.last {
                let since = calendar.dateComponents([.day], from: last, to: start).day ?? 0
                restLeft = max(restDays - (since - 1), 0)
            }
            if restLeft > 0 {
                out.append(.rest)
                restLeft -= 1
            } else {
                out.append(.train(next))
                next = (next + 1) % routineCount
                if next == 0 { restLeft = restDays }
            }
        }
        // Following days, assuming the plan is followed.
        while out.count < count {
            if restLeft > 0 {
                out.append(.rest)
                restLeft -= 1
            } else {
                out.append(.train(next))
                next = (next + 1) % routineCount
                if next == 0 { restLeft = restDays }
            }
        }
        return out
    }
}
