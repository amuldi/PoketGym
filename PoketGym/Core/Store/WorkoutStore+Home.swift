import Foundation

/// Read-only helpers the Home and routine screens use.
extension WorkoutStore {
    /// Muscles a routine trains, as intensities (sum of each exercise's contribution weights).
    func muscleLevels(for routine: Routine) -> [Muscle: MuscleIntensity] {
        var loads: [Muscle: Double] = [:]
        for id in routine.exerciseIDs {
            for c in exercise(id: id)?.contributions ?? [] { loads[c.muscle, default: 0] += c.weight }
        }
        return MuscleIntensity.levels(loads: loads)
    }

    /// True once the user has planned anything; days without a routine are then rest days.
    var hasWeekPlan: Bool { planMode == .rotation || !weekPlan.isEmpty }

    func plannedRoutine(weekday: Int) -> Routine? {
        weekPlan[weekday].flatMap { id in routines.first { $0.id == id } }
    }

    /// The rotation for the coming `count` days, starting today.
    func rotationDays(count: Int = 7, now: Date = .now) -> [Routine?] {
        let calendar = Calendar.current
        let days = Set(sessions.filter { $0.date >= rotationStart }.map { calendar.startOfDay(for: $0.date) }).sorted()
        return RotationPlan(routineCount: routines.count, restAfter: routines.map(restAfter))
            .days(workoutDays: days, count: count, today: now, calendar: calendar)
            .map { day in if case .train(let i) = day { routines[i] } else { nil } }
    }

    /// Without any plan, routines simply follow one another.
    var nextRotationRoutine: Routine? { routines.isEmpty ? nil : routines[sessions.count % routines.count] }

    /// Today's routine: the weekday's pinned routine, today's step of the rotation, or, with no plan
    /// at all, the next routine in order.
    var todayRoutine: Routine? {
        switch planMode {
        case .rotation: return rotationDays(count: 1).first ?? nil
        case .weekday: return weekPlan.isEmpty ? nextRotationRoutine : plannedRoutine(weekday: Calendar.current.component(.weekday, from: .now))
        }
    }

    var isRestDay: Bool { hasWeekPlan && todayRoutine == nil }

    /// Rough length of a workout with `sets` sets, from how long the user's own sets take
    /// (logged duration over set count, typical sessions only); 4.5 minutes a set without history.
    /// Rounded to 5 minutes.
    func estimatedMinutes(sets: Int) -> Int {
        let perSet = sessions.compactMap { s -> Double? in
            guard s.sets.count >= 3, let last = s.sets.map(\.date).max() else { return nil }
            let minutes = last.timeIntervalSince(s.date) / 60
            return (5...240).contains(minutes) ? minutes / Double(s.sets.count) : nil
        }
        let average = perSet.isEmpty ? 4.5 : perSet.reduce(0, +) / Double(perSet.count)
        return max(Int((average * Double(sets) / 5).rounded()) * 5, 5)
    }

    /// Sets of the most recent finished session that included the exercise ("지난번").
    func lastSets(for exerciseID: String) -> [WorkoutSet] {
        let byExercise: [String: [WorkoutSet]] = memoized("lastSets") {
            var result: [String: [WorkoutSet]] = [:]
            for session in sessions {   // newest first
                for group in Self.groupedByExercise(session.sets) where result[group.exerciseID] == nil {
                    result[group.exerciseID] = group.sets
                }
            }
            return result
        }
        return byExercise[exerciseID] ?? []
    }

    /// One exercise across every session, oldest first: the numbers its trend graph draws.
    func exerciseHistory(_ exerciseID: String) -> [ExerciseSessionPoint] {
        memoized("history.\(exerciseID)") {
            let analyzer = PersonalRecordAnalyzer(exercises: ExerciseLibrary.byID, bodyweightKg: latestBodyweightKg)
            return sessions.reversed().compactMap { session -> ExerciseSessionPoint? in
                let sets = session.sets.filter { $0.exerciseID == exerciseID && !$0.isWarmup }
                guard !sets.isEmpty else { return nil }
                if sets.contains(where: \.isCardio) {
                    let minutes = sets.compactMap(\.durationSeconds).reduce(0, +) / 60
                    let km = sets.compactMap(\.distanceKm).reduce(0, +)
                    return ExerciseSessionPoint(date: session.date, topWeight: 0, e1RM: nil, volume: 0, minutes: minutes, km: km > 0 ? km : nil)
                }
                return ExerciseSessionPoint(date: session.date, topWeight: sets.map(\.weight).max() ?? 0,
                                            e1RM: sets.compactMap(analyzer.e1RM(of:)).max(),
                                            volume: sets.reduce(0) { $0 + $1.volume }, minutes: nil, km: nil)
            }
        }
    }

    func sessions(on day: Date, calendar: Calendar = .current) -> [WorkoutSession] {
        sessions.filter { calendar.isDate($0.date, inSameDayAs: day) }
    }

    /// Stickers earned on `day`, in the order they were earned, without repeats. The month grid asks
    /// for every day on every redraw, so all days are grouped once per data change.
    func stickers(on day: Date, calendar: Calendar = .current) -> [Sticker] {
        let byDay: [Date: [Sticker]] = memoized("stickersByDay") {
            var result: [Date: [Sticker]] = [:]
            var seen: [Date: Set<String>] = [:]
            for session in sessions.sorted(by: { $0.date < $1.date }) {
                let key = calendar.startOfDay(for: session.date)
                for id in reviews[session.id]?.stickerIDs ?? [] where seen[key, default: []].insert(id).inserted {
                    if let sticker = StickerCatalog.byID[id] { result[key, default: []].append(sticker) }
                }
            }
            return result
        }
        return byDay[calendar.startOfDay(for: day)] ?? []
    }

    /// Muscles trained today as intensities.
    func todayMuscleLevels(now: Date = .now) -> [Muscle: MuscleIntensity] {
        MuscleIntensity.levels(loads: muscleLoads(.today, now: now))
    }
}

extension WorkoutStore {
    /// When a sticker was first earned, if ever.
    func firstEarnedDate(of stickerID: String) -> Date? {
        reviews.values.filter { $0.stickerIDs.contains(stickerID) }.map(\.date).min()
    }

    /// Stickers in the order they were earned, newest first, without repeats.
    func recentStickers(limit: Int) -> [Sticker] {
        memoized("recentStickers.\(limit)") { computeRecentStickers(limit: limit) }
    }

    private func computeRecentStickers(limit: Int) -> [Sticker] {
        var seen = Set<String>()
        return reviews.values.sorted { $0.date > $1.date }
            .flatMap { $0.stickerIDs.reversed() }
            .filter { seen.insert($0).inserted }
            .prefix(limit)
            .compactMap { StickerCatalog.byID[$0] }
    }
}

/// One session's numbers for one exercise.
struct ExerciseSessionPoint: Identifiable, Equatable, Sendable {
    let date: Date
    /// Heaviest working set, kg.
    let topWeight: Double
    let e1RM: Double?
    let volume: Double
    /// Cardio only.
    let minutes: Double?
    let km: Double?

    var id: Date { date }
}
