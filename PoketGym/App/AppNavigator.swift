import SwiftUI

/// Where the app is: selected tab, the analysis page and the My Page stack. Shared so one screen
/// can send the user to another tab (the home week card opens the training analysis, and so on).
@MainActor
@Observable
final class AppNavigator {
    var tab: AppTab
    var insightPage: InsightsView.Page
    var myPath: [MyRoute]

    init(tab: AppTab = .home, insightPage: InsightsView.Page = .today, myPath: [MyRoute] = []) {
        self.tab = tab
        self.insightPage = insightPage
        self.myPath = myPath
    }

    func showInsight(_ page: InsightsView.Page) {
        insightPage = page
        tab = .insight
    }

    func showMyPage(_ route: MyRoute) {
        myPath = [route]
        tab = .mypage
    }
}
