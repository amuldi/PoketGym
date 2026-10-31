import SwiftUI
import UserNotifications

/// Daily workout reminder at a chosen time, on the planned weekdays (every day without a plan).
struct ReminderSettingsView: View {
    @Environment(\.theme) private var theme
    @Environment(\.openURL) private var openURL
    @AppStorage(WorkoutReminder.enabledKey) private var enabled = false
    @AppStorage(WorkoutReminder.minutesKey) private var minutes = WorkoutReminder.defaultMinutes
    @AppStorage(RestAlerts.enabledKey) private var restAlert = true
    @AppStorage(WorkoutSound.enabledKey) private var soundEffects = true
    let store: WorkoutStore
    @State private var denied = false

    private var time: Binding<Date> {
        Binding(
            get: { Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                minutes = (parts.hour ?? 19) * 60 + (parts.minute ?? 0)
                apply()
            }
        )
    }

    var body: some View {
        PGScreen {
            Text("알림").font(PGFont.question).padding(.top, 4)
            VStack(spacing: 0) {
                Toggle(isOn: Binding(get: { enabled }, set: { toggle($0) })) {
                    Text("운동 알림").font(.pg(size: 14))
                }
                .frame(minHeight: 44)
                .accessibilityIdentifier("reminder.toggle")
                if enabled {
                    Divider().overlay(.primary.opacity(0.12))
                    DatePicker("시간", selection: time, displayedComponents: .hourAndMinute)
                        .font(.pg(size: 14)).frame(minHeight: 44)
                }
            }
            .pgCard(padding: 12)
            VStack(alignment: .leading, spacing: 6) {
                Toggle(isOn: Binding(get: { restAlert }, set: { on in
                    restAlert = on
                    // Turning it on is the moment to ask for sound and banners.
                    if on { Task { denied = !((try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false) } }
                })) {
                    Text("휴식 끝 알림").font(.pg(size: 14))
                }
                .frame(minHeight: 44)
                .accessibilityIdentifier("reminder.rest")
                Text("앱을 나가 있어도 휴식이 끝나면 알려 드려요. 잠금 화면에는 남은 시간이 보여요.").font(.pg(size: 11)).muted()
                    .padding(.bottom, 4)
            }
            .pgCard(padding: 12)
            VStack(alignment: .leading, spacing: 6) {
                Toggle(isOn: $soundEffects) { Text("운동 효과음").font(.pg(size: 14)) }
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("reminder.sound")
                Text("휴식 끝 직전 틱 소리, 세트 완료, 무게를 돌릴 때만 나요. 무음 모드에서는 울리지 않아요.").font(.pg(size: 11)).muted()
                    .padding(.bottom, 4)
            }
            .pgCard(padding: 12)
            if enabled {
                VStack(alignment: .leading, spacing: 6) {
                    Text("알림을 받는 요일").font(PGFont.section)
                    Text(summary).font(PGFont.bodyBold)
                    Text("그날 운동을 이미 마쳤으면 알림을 보내지 않아요").font(.pg(size: 11)).muted()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .pgCard()
            }
            if denied {
                Button("알림이 꺼져 있어요. 설정에서 켜기") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .font(.pg(size: 13, weight: .bold)).foregroundStyle(.red)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
    }

    private var summary: String {
        let names = ["일", "월", "화", "수", "목", "금", "토"]
        guard store.hasWeekPlan else { return "매일" }
        if store.planMode == .rotation { return "순환 계획에서 운동하는 날" }
        return store.weekPlan.keys.sorted { ($0 + 5) % 7 < ($1 + 5) % 7 }.map { names[$0 - 1] }.joined(separator: " ") + "  계획한 요일"
    }

    private func toggle(_ on: Bool) {
        guard on else { enabled = false; apply(); return }
        Task {
            let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
            enabled = granted
            denied = !granted
            apply()
        }
    }

    private func apply() {
        WorkoutReminder.refresh(store: store)
    }
}

/// The daily workout reminder, as one notification per coming day rather than a repeating one, so
/// it follows plan changes and stays quiet on a day the workout is already done. Rescheduled on
/// launch, after a workout and whenever the plan changes.
enum WorkoutReminder {
    static let enabledKey = "reminderEnabled"
    static let minutesKey = "reminderMinutes"
    static let defaultMinutes = 19 * 60
    /// Days scheduled ahead; launching the app tops it up again.
    static let horizonDays = 14
    private static let prefix = "workout.reminder."

    struct Day: Equatable {
        let date: Date
        let body: String
    }

    /// The reminders for the coming days at `minutes` past midnight: planned days only once there is a
    /// plan, every day without one, never today once a workout is logged or the time has passed.
    @MainActor
    static func days(store: WorkoutStore, minutes: Int, now: Date = .now, calendar: Calendar = .current) -> [Day] {
        let today = calendar.startOfDay(for: now)
        let rotation = store.planMode == .rotation ? store.rotationDays(count: horizonDays, now: now) : []
        return (0..<horizonDays).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let fire = calendar.date(byAdding: .minute, value: minutes, to: day), fire > now else { return nil }
            if offset == 0, !store.sessions(on: now, calendar: calendar).isEmpty { return nil }
            let routine: Routine?
            switch store.planMode {
            case .rotation: routine = rotation[safe: offset] ?? nil
            case .weekday: routine = store.plannedRoutine(weekday: calendar.component(.weekday, from: day))
            }
            if store.hasWeekPlan, routine == nil { return nil }
            return Day(date: fire, body: routine.map { "오늘은 \($0.name) 하는 날이에요" } ?? "오늘 운동할 시간이에요")
        }
    }

    @MainActor
    static func refresh(store: WorkoutStore, now: Date = .now) {
        let defaults = UserDefaults.standard
        let enabled = defaults.bool(forKey: enabledKey)
        let minutes = defaults.object(forKey: minutesKey) as? Int ?? defaultMinutes
        let upcoming = enabled ? days(store: store, minutes: minutes, now: now) : []
        Task {
            let center = UNUserNotificationCenter.current()
            let old = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: old)
            for day in upcoming {
                let content = UNMutableNotificationContent()
                content.title = AppInfo.displayName
                content.body = day.body
                content.sound = .default
                let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: day.date)
                let id = prefix + String(Int(day.date.timeIntervalSince1970))
                try? await center.add(UNNotificationRequest(identifier: id, content: content,
                                                            trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
            }
        }
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}
