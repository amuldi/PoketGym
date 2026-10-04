import SwiftUI

@main
struct MORUApp: App {
    @State private var store = WorkoutStore.persistent()

    var body: some Scene {
        WindowGroup { RootTabView(store: store) }
    }
}
