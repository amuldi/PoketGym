import Foundation

/// One body-composition measurement (bioimpedance scale or analyzer result sheet).
struct BodyComposition: Identifiable, Hashable, Codable, Sendable {
    enum Source: String, Codable, CaseIterable, Sendable {
        case scan, health, manual

        var displayName: String {
            switch self {
            case .scan: "결과지 스캔"
            case .health: "건강 앱"
            case .manual: "직접 입력"
            }
        }
    }

    let id: UUID
    let date: Date
    let sex: BiologicalSex
    let heightCm: Double
    let weightKg: Double
    let bodyFatPercent: Double
    var skeletalMuscleKg: Double?
    let source: Source

    init(id: UUID = UUID(), date: Date, sex: BiologicalSex, heightCm: Double, weightKg: Double,
         bodyFatPercent: Double, skeletalMuscleKg: Double? = nil, source: Source) {
        self.id = id
        self.date = date
        self.sex = sex
        self.heightCm = heightCm
        self.weightKg = weightKg
        self.bodyFatPercent = bodyFatPercent
        self.skeletalMuscleKg = skeletalMuscleKg
        self.source = source
    }

    var fatMassKg: Double { weightKg * bodyFatPercent / 100 }
    var leanMassKg: Double { weightKg - fatMassKg }
    /// Fat-free mass index: lean mass / height(m)^2.
    var ffmi: Double { leanMassKg / pow(heightCm / 100, 2) }

    var isPlausible: Bool {
        (120...230).contains(heightCm) && (30...250).contains(weightKg) && (3...60).contains(bodyFatPercent)
            && (skeletalMuscleKg.map { $0 > 0 && $0 < weightKg } ?? true)
    }
}

/// Partially known measurement, e.g. from a scanned sheet, completed by the user before saving.
struct BodyCompositionDraft: Hashable, Sendable {
    var sex: BiologicalSex?
    var heightCm: Double?
    var weightKg: Double?
    var bodyFatPercent: Double?
    var bodyFatMassKg: Double?
    var skeletalMuscleKg: Double?
    var source: BodyComposition.Source = .manual

    /// Body fat %, falling back to fat mass / weight.
    var resolvedBodyFatPercent: Double? {
        if let bodyFatPercent { return bodyFatPercent }
        guard let fat = bodyFatMassKg, let weight = weightKg, weight > 0 else { return nil }
        return (fat / weight * 1000).rounded() / 10
    }

    var isEmpty: Bool {
        sex == nil && heightCm == nil && weightKg == nil && bodyFatPercent == nil && bodyFatMassKg == nil && skeletalMuscleKg == nil
    }

    func composition(date: Date = .now) -> BodyComposition? {
        guard let sex, let heightCm, let weightKg, let bf = resolvedBodyFatPercent else { return nil }
        let c = BodyComposition(date: date, sex: sex, heightCm: heightCm, weightKg: weightKg,
                                bodyFatPercent: bf, skeletalMuscleKg: skeletalMuscleKg, source: source)
        return c.isPlausible ? c : nil
    }
}
