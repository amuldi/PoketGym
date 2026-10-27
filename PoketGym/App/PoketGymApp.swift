import SwiftUI
import UserNotifications

@main
struct PoketGymApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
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

/// Shows reminders that fire while the app is open. The end-of-rest one stays quiet: the in-app
/// timer is already on screen and buzzes on its own.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        notification.request.identifier == "rest.end" ? [] : [.banner, .sound]
    }
}
