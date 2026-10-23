import Foundation

/// Collectible weight sticker ("오늘 든 무게 = 쌍봉낙타").
struct Sticker: Identifiable, Hashable, Sendable {
    enum Category: String, CaseIterable, Sendable {
        case animal, vehicle, object, military, aircraft, ship, structure
        case mythical, legendaryWeapon
        case fighter, carrier, weapon, armored, tank, missile, dinosaur

        var displayName: String {
            switch self {
            case .animal: "동물"
            case .vehicle: "차량"
            case .object: "물건"
            case .military: "군사"
            case .aircraft: "항공기"
            case .ship: "선박"
            case .structure: "건축물"
            case .mythical: "신화 속 생물"
            case .legendaryWeapon: "전설의 무기"
            case .fighter: "전투기"
            case .carrier: "항공모함"
            case .weapon: "무기"
            case .armored: "장갑차"
            case .tank: "탱크"
            case .missile: "미사일"
            case .dinosaur: "공룡과 고대 생물"
            }
        }

        /// Sort rank in the sticker book: animals, dinosaurs and myths come first.
        var bookRank: Int {
            switch self {
            case .animal: 0
            case .dinosaur: 1
            case .mythical: 2
            default: 3
            }
        }
    }

    struct ImageCredit: Hashable, Sendable {
        let artist: String
        let license: String
        let sourceURL: String

        /// Drawn in-house because no free photo of the object alone exists.
        static let inHouse = ImageCredit(artist: AppInfo.displayName, license: "자체 제작", sourceURL: "")

        var isInHouse: Bool { sourceURL.isEmpty }
    }

    let id: String
    let nameKo: String
    let category: Category
    /// Korean counter word, e.g. 마리 / 대 / 척 / 기.
    let counter: String
    let kg: Double
    let weightNote: String
    var trivia: String? = nil
    /// Credit for the bundled, background-removed Wikimedia Commons image.
    let credit: ImageCredit

    var imageName: String { "Stickers/\(id)" }
    var isIllustration: Bool { credit.isInHouse }
    /// A weight people can picture: not a myth, a legendary weapon or a fossil estimate.
    var hasFamiliarWeight: Bool { ![.mythical, .legendaryWeapon, .dinosaur].contains(category) }
}
