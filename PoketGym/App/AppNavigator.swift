import SwiftUI

/// Where the app is: selected tab, the analysis page and the My Page stack. Shared so one screen
/// can send the user to another tab (the home week card opens the training analysis, and so on).
@MainActor
@Observable
final class AppNavigator {
    var tab: AppTab
    var insightPage: InsightsView.Page
    var myPath: [MyRoute]
    /// A sticker the result screen just sent to today's calendar cell; the calendar bounces it in and clears it.
    var stuckSticker: String?
    /// Set by a screen that offers "첫 운동 시작"; the root opens the start sheet and clears it.
    var wantsStart = false
    /// True while a screen shows its own bottom action (the routine detail), so the tab bar steps aside.
    var hidesTabBar = false
    /// A routine just deleted from its detail screen; the routine list offers to undo it for a few seconds.
    var deletedRoutine: WorkoutStore.DeletedRoutine?

    init(tab: AppTab = .home, insightPage: InsightsView.Page = .today, myPath: [MyRoute] = []) {
        self.tab = tab
        self.insightPage = insightPage
        self.myPath = myPath
    }

}
