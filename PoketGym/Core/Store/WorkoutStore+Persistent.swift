import Foundation
import SwiftData

extension WorkoutStore {
    /// Store backed by the on-disk SwiftData database, seeded with `SampleData` on first launch.
    /// Falls back to an in-memory database if the on-disk one cannot be opened.
    static func persistent() -> WorkoutStore {
        let container: ModelContainer
        if let onDisk = try? SwiftDataWorkoutRepository.makeContainer(url: defaultStoreURL()) {
            container = onDisk
        } else if let memory = try? SwiftDataWorkoutRepository.makeContainer(inMemory: true) {
            container = memory
        } else {
            return WorkoutStore()
        }
        return WorkoutStore(repository: SwiftDataWorkoutRepository(container: container))
    }

    private static func defaultStoreURL() throws -> URL {
        let dir = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                              appropriateFor: nil, create: true)
        return dir.appendingPathComponent("PoketGym.store")
    }
}
