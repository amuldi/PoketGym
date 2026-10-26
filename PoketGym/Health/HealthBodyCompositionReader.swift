import Foundation
import HealthKit

/// Reads the latest body-composition values that a smart scale or analyzer app saved to the Health app.
/// Apple Watch itself does not measure body fat, so these come from connected devices/apps.
@MainActor
final class HealthBodyCompositionReader {
    private let store = HKHealthStore()

    static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    private static let quantityTypes: [HKQuantityTypeIdentifier] = [.bodyFatPercentage, .bodyMass, .height, .leanBodyMass]

    func latestDraft() async throws -> BodyCompositionDraft {
        var read: Set<HKObjectType> = Set(Self.quantityTypes.map { HKQuantityType($0) })
        read.insert(HKCharacteristicType(.biologicalSex))
        read.insert(HKCharacteristicType(.dateOfBirth))
        try await store.requestAuthorization(toShare: [], read: read)

        var draft = BodyCompositionDraft(source: .health)
        if let fat = try await latest(.bodyFatPercentage, unit: .percent()) { draft.bodyFatPercent = (fat * 1000).rounded() / 10 }
        draft.weightKg = try await latest(.bodyMass, unit: .gramUnit(with: .kilo))
        draft.heightCm = try await latest(.height, unit: .meterUnit(with: .centi))
        if draft.bodyFatPercent == nil, let lean = try await latest(.leanBodyMass, unit: .gramUnit(with: .kilo)), let w = draft.weightKg {
            draft.bodyFatMassKg = w - lean
        }
        switch (try? store.biologicalSex())?.biologicalSex {
        case .male: draft.sex = .male
        case .female: draft.sex = .female
        default: break
        }
        return draft
    }

    /// Full years since the date of birth in the Health app; nil when it is not set or not shared.
    func ageYears(now: Date = .now) async -> Int? {
        guard Self.isAvailable else { return nil }
        try? await store.requestAuthorization(toShare: [], read: [HKCharacteristicType(.dateOfBirth)])
        guard let parts = try? store.dateOfBirthComponents(), let birth = Calendar.current.date(from: parts) else { return nil }
        let years = Calendar.current.dateComponents([.year], from: birth, to: now).year
        return years.flatMap { (14...90).contains($0) ? $0 : nil }
    }

    private func latest(_ id: HKQuantityTypeIdentifier, unit: HKUnit) async throws -> Double? {
        let descriptor = HKSampleQueryDescriptor(predicates: [.quantitySample(type: HKQuantityType(id))],
                                                 sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
                                                 limit: 1)
        return try await descriptor.result(for: store).first?.quantity.doubleValue(for: unit)
    }
}
