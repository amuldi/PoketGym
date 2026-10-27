import SwiftUI
import UserNotifications

/// What the app keeps and where, in plain words. The same text as docs/PRIVACY.md, which is the page
/// linked from the App Store listing.
struct PrivacyView: View {
    @Environment(\.theme) private var theme

    static let sections: [(title: String, body: String)] = [
        ("모든 기록은 이 iPhone에만 있어요",
         "운동, 루틴, 체성분, 스티커, 메모, 프로필 사진은 기기 안에만 저장돼요. PokétGym은 서버가 없고 계정도 만들지 않아서, 개발자를 포함해 누구에게도 전송되지 않아요."),
        ("건강 앱 데이터",
         "연결하면 수면, 안정 심박수, 심박 변이도, 걸음 수, 활동 칼로리를 읽어 오늘의 준비도를 계산하고, 체중·체지방률·키를 읽어 피지컬 레벨을 계산해요. 읽기만 하고 건강 앱에 쓰지 않으며, 읽은 값은 이 기기 밖으로 나가지 않아요. 광고나 마케팅에 쓰지 않아요."),
        ("카메라와 사진",
         "체성분 결과지를 찍거나, 공유 카드 배경이나 프로필 사진을 고를 때만 써요. 결과지의 글자는 기기 안에서 읽고 사진은 남기지 않아요. 프로필 사진은 작게 줄인 사본만 기기에 저장해요."),
        ("알림",
         "운동 알림, 휴식 끝 알림, 체성분 측정 알림은 모두 기기에서 예약하는 알림이에요. 외부 서버를 거치지 않아요."),
        ("백업과 내보내기",
         "백업 파일과 CSV는 직접 고른 곳(파일 앱, 메시지 등)으로만 보내져요. 앱을 지우면 기기 안의 기록도 함께 지워지니, 폰을 바꾸기 전에는 백업 파일을 만들어 두세요."),
        ("지우기",
         "설정 > 모든 데이터 지우기로 언제든 전부 지울 수 있어요. 건강 앱 권한은 iPhone 설정 > 건강 > 데이터 접근 및 기기에서 끌 수 있어요."),
    ]

    var body: some View {
        PGScreen {
            Text("개인정보 처리방침").font(PGFont.question).padding(.top, 4)
            ForEach(Self.sections, id: \.title) { section in
                VStack(alignment: .leading, spacing: 6) {
                    Text(section.title).font(PGFont.bodyBold)
                    Text(section.body).font(PGFont.caption).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Text("시행일 2026년 10월 27일").font(.pg(size: 11)).muted()
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
    }
}

/// Clears what lives outside the workout store, for "모든 데이터 지우기".
@MainActor
enum AppReset {
    static func eraseEverything(store: WorkoutStore, profile: ProfileStore) {
        store.eraseAllData()
        profile.name = ""
        profile.setPhoto(nil)
        let defaults = UserDefaults.standard
        let keys = defaults.dictionaryRepresentation().keys.filter { key in
            key.hasPrefix("exerciseNote.") || [
                "pinnedRoutines", CustomExercises.storageKey, WorkoutStore.healthConnectedKey, WorkoutDraft.storageKey,
                WorkoutReminder.enabledKey, WorkoutReminder.minutesKey, Onboarding.doneKey, "insightHealthExpanded", "resultDetailsExpanded",
            ].contains(key)
        }
        keys.forEach(defaults.removeObject(forKey:))
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        RestAlerts.clear()
    }
}
