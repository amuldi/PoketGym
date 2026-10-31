import ActivityKit
import SwiftUI
import WidgetKit

@main
struct PoketGymWidgets: WidgetBundle {
    var body: some Widget {
        RestLiveActivity()
        WeekWidget()
    }
}

/// Rest countdown while the app is in the background: big remaining time, the exercise and what
/// comes next. Dark, with the countdown as the only bright element.
struct RestLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RestActivityAttributes.self) { context in
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("휴식").font(.system(size: 12, weight: .bold)).foregroundStyle(.white.opacity(0.6))
                    Text(timerInterval: Date.now...max(context.state.end, .now), countsDown: true)
                        .font(.system(size: 34, weight: .heavy, design: .rounded)).monospacedDigit()
                        .foregroundStyle(.white)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(context.state.exerciseName).font(.system(size: 15, weight: .bold)).lineLimit(1).foregroundStyle(.white)
                    Text(context.state.nextLabel).font(.system(size: 12)).foregroundStyle(.white.opacity(0.6)).lineLimit(1)
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 14)
            .activityBackgroundTint(Color(red: 0.05, green: 0.05, blue: 0.06))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text("휴식").font(.system(size: 13, weight: .bold)).foregroundStyle(.secondary)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(timerInterval: Date.now...max(context.state.end, .now), countsDown: true)
                        .font(.system(size: 22, weight: .heavy, design: .rounded)).monospacedDigit()
                        .frame(maxWidth: 80, alignment: .trailing)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text(context.state.exerciseName).font(.system(size: 14, weight: .bold)).lineLimit(1)
                        Spacer()
                        Text(context.state.nextLabel).font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                }
            } compactLeading: {
                Image(systemName: "timer")
            } compactTrailing: {
                Text(timerInterval: Date.now...max(context.state.end, .now), countsDown: true)
                    .monospacedDigit().frame(maxWidth: 44)
            } minimal: {
                Image(systemName: "timer")
            }
        }
    }
}
