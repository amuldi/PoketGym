import Foundation

enum Muscle: String, CaseIterable, Identifiable, Codable, Sendable {
    case chest, back, shoulder, biceps, triceps, abs, glute, quadriceps, hamstring, calf

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .chest: "가슴"
        case .back: "등"
        case .shoulder: "어깨"
        case .biceps: "이두"
        case .triceps: "삼두"
        case .abs: "복근"
        case .glute: "둔근"
        case .quadriceps: "대퇴사두"
        case .hamstring: "햄스트링"
        case .calf: "종아리"
        }
    }
}
