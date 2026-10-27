import Foundation

/// One 0...100 readiness score built from whatever signals exist: the check-in survey, last night's
/// sleep, resting heart rate and HRV against the personal baseline, and how recovered the muscles are.
struct ReadinessScore: Sendable, Equatable {
    struct Part: Sendable, Equatable, Identifiable {
        let id: String
        let title: String
        /// 0...100
        let score: Double
        let detail: String
    }

    let parts: [Part]

    var value: Double? {
        guard !parts.isEmpty else { return nil }
        return parts.reduce(0) { $0 + $1.score } / Double(parts.count)
    }

    var label: String {
        guard let value else { return "" }
        switch value {
        case 75...: return "무게를 올려도 좋은 날"
        case 55..<75: return "평소대로 운동해요"
        default: return "가볍게 쉬어 가요"
        }
    }

    init(survey: ConditionSurvey?, health: DailyHealth?, restingBaseline: Double?, hrvBaseline: Double?, muscleRecovery: Double?) {
        var parts: [Part] = []
        if let survey {
            parts.append(Part(id: "survey", title: "컨디션", score: survey.readiness, detail: "설문"))
        }
        if let sleep = health?.sleepHours {
            let score = min(max((sleep - 4) / 3.5, 0), 1) * 100
            parts.append(Part(id: "sleep", title: "수면", score: score, detail: String(format: "%.1f시간", sleep)))
        }
        if let rhr = health?.restingHR, let base = restingBaseline, base > 0 {
            // Each bpm above baseline costs about 6 points; below baseline caps at 100.
            let score = min(max(80 - (rhr - base) * 6, 0), 100)
            let diff = Int((rhr - base).rounded())
            parts.append(Part(id: "rhr", title: "안정 심박", score: score, detail: diff == 0 ? "평소와 같음" : "평소보다 \(diff > 0 ? "+" : "")\(diff)"))
        }
        if let hrv = health?.hrv, let base = hrvBaseline, base > 0 {
            let score = min(max(70 + (hrv / base - 1) * 100, 0), 100)
            parts.append(Part(id: "hrv", title: "HRV", score: score, detail: "\(Int(hrv))ms"))
        }
        if let muscleRecovery {
            parts.append(Part(id: "muscle", title: "근육 회복", score: min(max(muscleRecovery, 0), 1) * 100, detail: "\(Int((muscleRecovery * 100).rounded()))%"))
        }
        self.parts = parts
    }
}
