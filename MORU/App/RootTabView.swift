import SwiftUI

struct RootTabView: View {
    private let sessions = MockWorkoutData.sessions()

    var body: some View {
        TabView {
            HomeView(sessions: sessions)
                .tabItem { Label("홈", systemImage: "house") }
            WorkoutView(sessions: sessions)
                .tabItem { Label("운동", systemImage: "figure.strengthtraining.traditional") }
            InsightsView(sessions: sessions)
                .tabItem { Label("인사이트", systemImage: "chart.bar") }
        }
    }
}
