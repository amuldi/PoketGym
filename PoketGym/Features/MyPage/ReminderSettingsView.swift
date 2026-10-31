import SwiftUI
import UserNotifications

/// Daily workout reminder at a chosen time, on the planned weekdays (every day without a plan).
struct ReminderSettingsView: View {
    @Environment(\.theme) private var theme
    @Environment(\.openURL) private var openURL
    @AppStorage("reminderEnabled") private var enabled = false
    @AppStorage("reminderMinutes") private var minutes = 19 * 60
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
        return store.weekPlan.keys.sorted().map { names[$0 - 1] }.joined(separator: " ") + "  계획한 요일"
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
        let planned = Dictionary(uniqueKeysWithValues: store.weekPlan.compactMap { day, id in
            store.routines.first { $0.id == id }.map { (day, $0.name) }
        })
        WorkoutReminder.schedule(enabled: enabled, minutes: minutes, plannedRoutineNames: planned, hasPlan: store.hasWeekPlan)
    }
}

enum WorkoutReminder {
    private static let prefix = "workout.reminder."

    static func schedule(enabled: Bool, minutes: Int, plannedRoutineNames: [Int: String], hasPlan: Bool) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: (1...7).map { prefix + String($0) })
        guard enabled else { return }
        for weekday in 1...7 where !hasPlan || plannedRoutineNames[weekday] != nil {
            let content = UNMutableNotificationContent()
            content.title = AppInfo.displayName
            content.body = plannedRoutineNames[weekday].map { "오늘은 \($0) 운동하는 날이에요" } ?? "오늘 운동할 시간이에요"
            content.sound = .default
            var parts = DateComponents()
            parts.weekday = weekday
            parts.hour = minutes / 60
            parts.minute = minutes % 60
            center.add(UNNotificationRequest(identifier: prefix + String(weekday), content: content,
                                             trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: true)))
        }
    }
}
