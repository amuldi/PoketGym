import SwiftUI

struct RootTabView: View {
    @State private var workoutStore: WorkoutStore

    init(store: WorkoutStore) {
        _workoutStore = State(initialValue: store)
    }

    var body: some View {
        TabView {
            HomeView(sessions: workoutStore.sessions)
                .tabItem { Label("홈", systemImage: "house") }
            WorkoutView(store: workoutStore)
                .tabItem { Label("운동", systemImage: "figure.strengthtraining.traditional") }
            RoutineListView(store: workoutStore)
                .tabItem { Label("루틴", systemImage: "list.bullet.rectangle") }
            InsightsView(sessions: workoutStore.sessions)
                .tabItem { Label("인사이트", systemImage: "chart.bar") }
            MyPageView()
                .tabItem { Label("마이페이지", systemImage: "person.crop.circle") }
        }
    }
}
