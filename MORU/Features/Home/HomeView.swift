import SwiftUI

struct HomeView: View {
    let sessions: [WorkoutSession]

    var body: some View {
        NavigationStack {
            List {
                Section("최근 세션") {
                    ForEach(sessions) { s in
                        LabeledContent(s.date.formatted(date: .abbreviated, time: .omitted),
                                       value: "\(s.sets.count) 세트")
                    }
                }
            }
            .navigationTitle("MORU")
        }
    }
}
