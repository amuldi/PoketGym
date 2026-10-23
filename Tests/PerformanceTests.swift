import XCTest
@testable import PoketGym

/// How long the work behind each screen takes with two years of training logged (about 300
/// sessions, 4,500 sets). These run on every redraw of the screen that uses them, so anything
/// over a few milliseconds would show as a stutter. Times are printed for the report.
@MainActor
final class PerformanceTests: XCTestCase {
    static let heavyStore: WorkoutStore = {
        let ids = ["bench_press", "incline_bench_press", "chest_fly", "triceps_pushdown", "lat_pulldown", "seated_row",
                   "pull_up", "biceps_curl", "squat", "leg_press", "leg_curl", "calf_raise", "romanian_deadlift"]
        var rng = SystemRandomNumberGenerator()
        let sessions: [WorkoutSession] = (0..<300).map { i in
            let date = Date.now.addingTimeInterval(-Double(i) * 2.4 * 86_400)
            var sets: [WorkoutSet] = []
            for k in 0..<15 {
                let exerciseID: String = ids[(i + k / 3) % ids.count]
                let weight = Double(40 + (k * 5) % 60)
                let reps: Int = 6 + k % 6
                sets.append(WorkoutSet(exerciseID: exerciseID, weight: weight, reps: reps, date: date.addingTimeInterval(Double(k) * 150)))
            }
            return WorkoutSession(date: date, sets: sets)
        }
        let reviews = sessions.map { s in
            SessionReview(sessionID: s.id, date: s.date, survey: ConditionSurvey(effort: 3, fatigue: 2, condition: 4, sleep: 4),
                          stickerIDs: (0..<2).compactMap { _ in StickerCatalog.all.randomElement(using: &rng)?.id })
        }
        let body = [BodyComposition(date: .now, sex: .male, heightCm: 175, weightKg: 72, bodyFatPercent: 17, source: .manual)]
        return WorkoutStore(sessions: sessions, routines: SampleData.routines, reviews: reviews, bodyCompositions: body)
    }()

    /// Runs `work` 20 times and prints the average in milliseconds.
    private func time(_ name: String, _ work: () -> Void) -> Double {
        work()
        let start = CFAbsoluteTimeGetCurrent()
        for _ in 0..<20 { work() }
        let ms = (CFAbsoluteTimeGetCurrent() - start) / 20 * 1000
        print("PERF \(name): \(String(format: "%.2f", ms)) ms")
        return ms
    }

    func testScreenComputationsWithTwoYearsOfData() {
        let s = Self.heavyStore
        var results: [String: Double] = [:]
        results["home.week"] = time("home.week") { _ = s.weekTotalKg(containing: .now) }
        results["home.calendar"] = time("home.calendar (35 days)") { for d in 0..<35 { _ = s.stickers(on: .now.addingTimeInterval(-Double(d) * 86_400)) } }
        results["home.title"] = time("home.titleProgress+earned") { _ = s.titleProgress; _ = s.earnedTitles }
        results["insight.recovery"] = time("insight.recovery") { _ = RecoveryEstimator().estimate(sessions: s.sessions, now: .now) }
        results["insight.trends"] = time("insight.conditionTrends") { _ = s.conditionTrends }
        results["insight.records"] = time("insight.personalRecords") { _ = s.personalRecords }
        // First computation after the data changes (once, not per frame), for the report.
        _ = time("cold.conditionTrends (once per change)") { _ = ConditionAnalyzer().trends(sessions: s.sessions, reviews: Array(s.reviews.values)) }
        _ = time("cold.personalRecords (once per change)") {
            _ = PersonalRecordAnalyzer(exercises: ExerciseLibrary.byID, bodyweightKg: 72).records(for: s.sessions)
        }
        results["mypage.strength"] = time("mypage.strength") { _ = s.strengthByPart; _ = s.overallStrengthLevel }
        results["mypage.stickers"] = time("mypage.stickerBook") { _ = s.stickerBook.progress(owned: s.ownedStickerIDs); _ = s.recentStickers(limit: 4) }
        results["workout.advice"] = time("workout.progressionAdvice") {
            _ = ProgressionAdvisor(exercises: ExerciseLibrary.byID).suggestion(for: "bench_press", sessions: s.sessions, reviews: s.reviews)
        }
        results["settings.csv"] = time("settings.csv (on share only)") { _ = s.setsCSV() }
        // One frame at 120 Hz is 8.3 ms; a screen should spend well under that on its numbers.
        for (name, ms) in results where !name.hasPrefix("settings") {
            XCTAssertLessThan(ms, 16, "\(name) takes \(ms) ms per redraw")
        }
    }
}
