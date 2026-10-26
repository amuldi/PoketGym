import Foundation

/// Split rotation: train the routines in order, one per workout, then rest `restDays` days and start
/// again (3-split + 1 rest: A, B, C, rest, A, ...). Driven by the workouts actually logged since the
/// rotation began, so a missed day pushes the plan back instead of skipping a routine.
struct RotationPlan: Sendable {
    let routineCount: Int
    /// Rest days after each routine, by position (`restAfter[2]` is the rest after the third routine).
    let restAfter: [Int]

    /// Rest only after the last routine of the round.
    init(routineCount: Int, restDays: Int) {
        self.init(routineCount: routineCount, restAfter: Array(repeating: 0, count: max(routineCount - 1, 0)) + (routineCount > 0 ? [restDays] : []))
    }

    init(routineCount: Int, restAfter: [Int]) {
        self.routineCount = routineCount
        self.restAfter = restAfter
    }

    private func rest(after index: Int) -> Int { restAfter.indices.contains(index) ? max(restAfter[index], 0) : 0 }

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
        var next = done % routineCount
        var restLeft = 0
        // Today's state, from the last logged workout.
        if let last = workoutDays.last {
            let lastIndex = (done - 1) % routineCount
            if calendar.isDate(last, inSameDayAs: start) {
                out.append(.train(lastIndex))
                restLeft = rest(after: lastIndex)
            } else {
                let since = calendar.dateComponents([.day], from: last, to: start).day ?? 0
                restLeft = max(rest(after: lastIndex) - (since - 1), 0)
            }
        }
        // Today (if not trained yet) and the following days, assuming the plan is followed.
        while out.count < count {
            if restLeft > 0 {
                out.append(.rest)
                restLeft -= 1
            } else {
                out.append(.train(next))
                restLeft = rest(after: next)
                next = (next + 1) % routineCount
            }
        }
        return out
    }
}
