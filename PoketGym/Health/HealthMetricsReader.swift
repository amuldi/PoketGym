import Foundation
import HealthKit

/// Reads the last days of sleep, heart rate, HRV, steps and active energy from the Health app,
/// which is where Apple Watch writes them.
@MainActor
final class HealthMetricsReader {
    private let store = HKHealthStore()
    private let calendar = Calendar.current

    static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    func fetch(days: Int = 14, now: Date = .now) async throws -> HealthMetrics {
        let types: Set<HKObjectType> = [HKQuantityType(.restingHeartRate), HKQuantityType(.heartRateVariabilitySDNN),
                                        HKQuantityType(.stepCount), HKQuantityType(.activeEnergyBurned), HKCategoryType(.sleepAnalysis)]
        try await store.requestAuthorization(toShare: [], read: types)
        let today = calendar.startOfDay(for: now)
        guard let start = calendar.date(byAdding: .day, value: -(days - 1), to: today) else { return HealthMetrics(days: []) }

        async let rhr = daily(.restingHeartRate, unit: HKUnit.count().unitDivided(by: .minute()), option: .discreteAverage, from: start, to: now)
        async let hrv = daily(.heartRateVariabilitySDNN, unit: .secondUnit(with: .milli), option: .discreteAverage, from: start, to: now)
        async let steps = daily(.stepCount, unit: .count(), option: .cumulativeSum, from: start, to: now)
        async let kcal = daily(.activeEnergyBurned, unit: .kilocalorie(), option: .cumulativeSum, from: start, to: now)
        async let sleep = sleepByDay(from: start.addingTimeInterval(-86_400), to: now)
        let (r, h, s, k, sl) = try await (rhr, hrv, steps, kcal, sleep)

        return HealthMetrics(days: (0..<days).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: start) else { return nil }
            return DailyHealth(date: date, sleepHours: sl[date], restingHR: r[date], hrv: h[date], steps: s[date], activeKcal: k[date])
        })
    }

    private func daily(_ id: HKQuantityTypeIdentifier, unit: HKUnit, option: HKStatisticsOptions,
                       from start: Date, to end: Date) async throws -> [Date: Double] {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        let descriptor = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(id), predicate: predicate), options: option,
            anchorDate: start, intervalComponents: DateComponents(day: 1))
        let collection = try await descriptor.result(for: store)
        var out: [Date: Double] = [:]
        collection.enumerateStatistics(from: start, to: end) { stats, _ in
            let quantity = option == .cumulativeSum ? stats.sumQuantity() : stats.averageQuantity()
            if let value = quantity?.doubleValue(for: unit) { out[stats.startDate] = value }
        }
        return out
    }

    /// Hours asleep, credited to the day the sleep ended on.
    private func sleepByDay(from start: Date, to end: Date) async throws -> [Date: Double] {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        let descriptor = HKSampleQueryDescriptor(predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: predicate)],
                                                 sortDescriptors: [SortDescriptor(\.endDate)])
        let asleep: Set<Int> = [HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue, HKCategoryValueSleepAnalysis.asleepCore.rawValue,
                                HKCategoryValueSleepAnalysis.asleepDeep.rawValue, HKCategoryValueSleepAnalysis.asleepREM.rawValue]
        var out: [Date: Double] = [:]
        for sample in try await descriptor.result(for: store) where asleep.contains(sample.value) {
            out[calendar.startOfDay(for: sample.endDate), default: 0] += sample.endDate.timeIntervalSince(sample.startDate) / 3600
        }
        return out
    }
}
