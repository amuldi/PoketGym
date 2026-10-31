import Foundation
import SwiftData

extension WorkoutStore {
    /// Store backed by the on-disk SwiftData database, seeded with the starter routines on first launch.
    /// Falls back to an in-memory database if the on-disk one cannot be opened.
    static func persistent() -> WorkoutStore {
        if let onDisk = try? SwiftDataWorkoutRepository.makeContainer(url: defaultStoreURL()) {
            return WorkoutStore(repository: SwiftDataWorkoutRepository(container: onDisk))
        }
        // Still usable, but nothing survives a quit: the store says so on every screen.
        let store: WorkoutStore
        if let memory = try? SwiftDataWorkoutRepository.makeContainer(inMemory: true) {
            store = WorkoutStore(repository: SwiftDataWorkoutRepository(container: memory))
        } else {
            store = WorkoutStore(sessions: [])
        }
        store.markStorageTemporary()
        return store
    }

    private static func defaultStoreURL() throws -> URL {
        let dir = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                              appropriateFor: nil, create: true)
        return dir.appendingPathComponent("PoketGym.store")
    }
}
