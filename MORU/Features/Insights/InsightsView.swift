import SwiftUI

struct InsightsView: View {
    let sessions: [WorkoutSession]

    private var loads: [RankedMuscleLoad] {
        RankedMuscleLoad.ranked(MuscleLoadCalculator().load(for: sessions))
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if loads.isEmpty {
                        Text("운동 기록이 없습니다.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(loads) { EstimatedLoadRow(item: $0) }
                    }
                } header: {
                    Text("추정 근육 부하 (Estimated Muscle Load)")
                } footer: {
                    Text(EstimateDisclaimer.muscleLoad)
                }

                // Placeholders: Lead wires these to Core/Analytics outputs during integration.
                InsightsPlaceholderSection(title: "근육 밸런스",
                                           systemImage: "scalemass",
                                           message: "부위별 추정 부하의 균형을 곧 보여드릴게요.")
                InsightsPlaceholderSection(title: "추정 회복 상태",
                                           systemImage: "bed.double",
                                           message: "최근 운동 기록 기반의 추정 회복 상태를 곧 보여드릴게요.")
                InsightsPlaceholderSection(title: "진행 상황",
                                           systemImage: "chart.line.uptrend.xyaxis",
                                           message: "기간별 볼륨 변화를 곧 보여드릴게요.")
            }
            .navigationTitle("인사이트")
        }
    }
}

/// Clearly-labelled "coming soon" section used until analytics are wired.
struct InsightsPlaceholderSection: View {
    let title: String
    let systemImage: String
    let message: String

    var body: some View {
        Section(title) {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text("준비 중")
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: systemImage)
            }
        }
    }
}

#Preview {
    InsightsView(sessions: MockWorkoutData.sessions())
}
