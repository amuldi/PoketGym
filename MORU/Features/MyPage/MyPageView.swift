import SwiftUI

struct MyPageView: View {
    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "-"
        let build = info?["CFBundleVersion"] as? String ?? "-"
        return "\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            List {
                Section("프로필") {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("게스트")
                            Text("프로필 기능은 준비 중입니다.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "person.crop.circle")
                    }
                }

                Section("단위") {
                    LabeledContent("무게", value: "kg")
                }

                Section("앱 정보") {
                    LabeledContent("앱 이름", value: "MORU")
                    LabeledContent("버전", value: appVersion)
                }

                Section("안내") {
                    Text(EstimateDisclaimer.general)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("마이페이지")
        }
    }
}

#Preview {
    MyPageView()
}
