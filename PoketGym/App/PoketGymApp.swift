import SwiftUI

@main
struct PoketGymApp: App {
    @State private var store = PoketGymApp.makeStore()

    init() { PGFont.register() }

    var body: some Scene {
        WindowGroup { RootTabView(store: store) }
    }

    @MainActor
    private static func makeStore() -> WorkoutStore {
        #if DEBUG
        if ProcessInfo.processInfo.environment["PG_DEMO"] == "1" { return DemoData.store() }
        // A first launch with nothing logged, in memory, to review the empty states.
        if ProcessInfo.processInfo.environment["PG_DEMO"] == "empty" { return WorkoutStore(sessions: []) }
        #endif
        return WorkoutStore.persistent()
    }
}
