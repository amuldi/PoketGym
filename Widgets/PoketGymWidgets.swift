import ActivityKit
import SwiftUI
import WidgetKit

@main
struct PoketGymWidgets: WidgetBundle {
    var body: some Widget {
        WorkoutLiveActivity()
        WeekWidget()
    }
}

/// The workout while the app is in the background: the elapsed time, the exercise and set being
/// done, and during a rest the countdown instead. Dark, with the clock as the only bright element.
struct WorkoutLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RestActivityAttributes.self) { context in
            let state = context.state
            let resting = Self.restEnd(context) != nil
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(resting ? "휴식" : state.pausedAt == nil ? "운동 중" : "일시정지")
                        .font(.system(size: 12, weight: .bold)).foregroundStyle(.white.opacity(0.6))
                    Self.clock(context).font(.system(size: 34, weight: .heavy, design: .rounded)).monospacedDigit()
                        .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(state.exerciseName).font(.system(size: 15, weight: .bold)).lineLimit(1).foregroundStyle(.white)
                    Text(resting ? state.nextLabel : state.setLabel).font(.system(size: 12)).foregroundStyle(.white.opacity(0.6)).lineLimit(1)
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 14)
            .activityBackgroundTint(Color(red: 0.05, green: 0.05, blue: 0.06))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let resting = Self.restEnd(context) != nil
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(resting ? "휴식" : "운동 중").font(.system(size: 13, weight: .bold)).foregroundStyle(.secondary)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Self.clock(context).font(.system(size: 22, weight: .heavy, design: .rounded)).monospacedDigit()
                        .frame(maxWidth: 90, alignment: .trailing)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text(context.state.exerciseName).font(.system(size: 14, weight: .bold)).lineLimit(1)
                        Spacer()
                        Text(resting ? context.state.nextLabel : context.state.setLabel).font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                }
            } compactLeading: {
                Image(systemName: resting ? "timer" : "figure.strengthtraining.traditional")
            } compactTrailing: {
                Self.clock(context).monospacedDigit().frame(maxWidth: 52)
            } minimal: {
                Image(systemName: resting ? "timer" : "figure.strengthtraining.traditional")
            }
        }
    }

    /// The rest end while a rest is running; once stale (the rest is over) the workout clock returns.
    private static func restEnd(_ context: ActivityViewContext<RestActivityAttributes>) -> Date? {
        guard let end = context.state.restEnd, !context.isStale, end > .now else { return nil }
        return end
    }

    private static func clock(_ context: ActivityViewContext<RestActivityAttributes>) -> Text {
        if let end = restEnd(context) {
            return Text(timerInterval: Date.now...end, countsDown: true)
        }
        let start = context.state.startDate
        return Text(timerInterval: start...start.addingTimeInterval(86_400), pauseTime: context.state.pausedAt, countsDown: false)
    }
}
