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
        #endif
        return WorkoutStore.persistent()
    }
}
