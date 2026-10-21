import SwiftUI

/// Apple Watch numbers reach the app through the Health app; this screen connects and refreshes that link.
struct DeviceSettingsView: View {
    @Environment(\.theme) private var theme
    @Environment(\.openURL) private var openURL
    let store: WorkoutStore
    @State private var loading = false

    var body: some View {
        let connected = store.health.map { !$0.isEmpty } ?? false
        PGScreen {
            Text("기기 연결").font(PGFont.question).padding(.top, 4)
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    Image(systemName: "applewatch").font(.system(size: 26)).frame(width: 48, height: 48)
                        .background(.primary.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Apple Watch와 건강 앱").font(PGFont.title)
                        HStack(spacing: 5) {
                            Circle().fill(connected ? theme.cardBar : Color.primary.opacity(0.3)).frame(width: 7, height: 7)
                            Text(connected ? "연결됨" : "연결 안 됨").font(.system(size: 12, weight: .bold)).muted()
                        }
                    }
                    Spacer()
                }
                if let latest = store.health?.latest, connected {
                    Text("최근 데이터  \(latest.date.formatted(.ko.month().day()))").font(.system(size: 12)).muted()
                }
                Button {
                    loading = true
                    Task { await store.loadHealth(); loading = false }
                } label: { Label(loading ? "불러오는 중" : connected ? "새로고침" : "연결하기", systemImage: "arrow.triangle.2.circlepath") }
                    .buttonStyle(PGButtonStyle())
                    .disabled(loading)
                    .accessibilityIdentifier("device.connect")
            }
            .pgCard()
            VStack(alignment: .leading, spacing: 10) {
                Text("가져오는 데이터").font(PGFont.label).muted()
                ForEach(["수면", "안정 심박수", "심박 변이도(HRV)", "걸음 수", "활동 칼로리", "체중과 체지방"], id: \.self) { item in
                    HStack { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(theme.cardBar); Text(item).font(.system(size: 14)) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .pgCard()
            Button("건강 앱 권한 바꾸기") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .font(.system(size: 13, weight: .bold)).muted()
            Text("워치 전용 앱은 아직 없어요. 워치에서 잰 값은 건강 앱을 거쳐 분석 탭에 나타나요.")
                .font(.system(size: 11)).muted()
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
    }
}
