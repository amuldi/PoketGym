import SwiftUI

struct SettingsView: View {
    @Environment(\.theme) private var theme
    @Environment(ProfileStore.self) private var profile
    @Environment(AppNavigator.self) private var navigator
    let store: WorkoutStore
    @State private var editingProfile = false
    @AppStorage("restSeconds") private var restSeconds = 90
    @AppStorage(WeightUnit.storageKey) private var unitRaw = WeightUnit.kg.rawValue
    @State private var importing = false
    @State private var restoreMessage: String?
    @State private var confirmingErase = false

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "-") (\(info?["CFBundleVersion"] as? String ?? "-"))"
    }

    var body: some View {
        PGScreen {
            Text("설정").font(PGFont.question).padding(.top, 4)
            Button { editingProfile = true } label: {
                HStack(spacing: 12) {
                    ProfileAvatar(size: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(profile.displayName).font(PGFont.title)
                        Text("프로필 편집").font(.pg(size: 12)).muted()
                    }
                    Spacer()
                    PGChevron()
                }
                .pgCard(padding: 12)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settings.profile")
            group("내 정보") {
                NavigationLink { PhysicalLevelView(store: store) } label: {
                    PGRow("신체 정보") {
                        HStack(spacing: 6) {
                            if let date = store.bodyCompositions.first?.date {
                                Text(date.formatted(.ko.month().day())).font(.pg(size: 13)).muted()
                            }
                            PGChevron()
                        }
                    }
                }
                divider
                NavigationLink { DeviceSettingsView(store: store) } label: {
                    PGRow("건강 앱과 기기") {
                        HStack(spacing: 6) {
                            Text(store.health != nil || store.isHealthConnected ? "연결됨" : "연결 안 됨").font(.pg(size: 13)).muted()
                            PGChevron()
                        }
                    }
                }
            }
            group("운동") {
                PGRow("단위") {
                    Menu {
                        ForEach(WeightUnit.allCases, id: \.self) { unit in
                            Button { unitRaw = unit.rawValue } label: {
                                if unitRaw == unit.rawValue { Label(unit.displayName, systemImage: "checkmark") } else { Text(unit.displayName) }
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(WeightUnit(rawValue: unitRaw)?.symbol ?? "kg").font(.pg(size: 13)).muted()
                            Image(systemName: "chevron.up.chevron.down").font(.pg(size: 11, weight: .bold)).opacity(0.5)
                        }
                    }
                    .accessibilityIdentifier("settings.unit")
                }
                divider
                PGRow("기본 휴식 시간") {
                    Menu {
                        ForEach([30, 60, 90, 120, 180], id: \.self) { seconds in
                            Button { restSeconds = seconds } label: {
                                if restSeconds == seconds { Label("\(seconds)초", systemImage: "checkmark") } else { Text("\(seconds)초") }
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text("\(restSeconds)초").font(.pg(size: 13)).monospacedDigit().muted()
                            Image(systemName: "chevron.up.chevron.down").font(.pg(size: 11, weight: .bold)).opacity(0.5)
                        }
                    }
                    .accessibilityIdentifier("settings.restSeconds")
                }
                divider
                NavigationLink { ReminderSettingsView(store: store) } label: {
                    PGRow("알림") { PGChevron() }
                }
            }
            group("데이터") {
                ShareLink(item: BackupFile(store: store), preview: SharePreview("PokétGym 백업")) {
                    PGRow("백업 파일 만들기") { Image(systemName: "square.and.arrow.up").font(.pg(size: 13, weight: .bold)).opacity(0.5) }
                }
                .accessibilityIdentifier("settings.backup")
                divider
                Button { importing = true } label: {
                    PGRow("백업에서 복원") { Image(systemName: "square.and.arrow.down").font(.pg(size: 13, weight: .bold)).opacity(0.5) }
                }
                .accessibilityIdentifier("settings.restore")
                divider
                ShareLink(item: SetsCSVFile(store: store), preview: SharePreview("PokétGym 운동 기록")) {
                    PGRow("운동 기록 CSV로 내보내기") { Image(systemName: "tablecells").font(.pg(size: 13, weight: .bold)).opacity(0.5) }
                }
                .accessibilityIdentifier("settings.csv")
                if let restoreMessage {
                    Text(restoreMessage).font(.pg(size: 12)).muted().frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
                }
            }
            group("정보") {
                NavigationLink { PrivacyView() } label: {
                    PGRow("개인정보 처리방침") { PGChevron() }
                }
                .accessibilityIdentifier("settings.privacy")
                divider
                NavigationLink { ImageCreditsView() } label: {
                    PGRow("이미지 출처") { PGChevron() }
                }
            }
            Button { confirmingErase = true } label: {
                Text("모든 데이터 지우기").font(.pg(size: 14, weight: .bold)).foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .pgCard(padding: 14)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settings.erase")
            VStack(alignment: .leading, spacing: 6) {
                Text(EstimateDisclaimer.general).font(.pg(size: 11)).muted()
                Text("버전 \(appVersion)").font(.pg(size: 11)).monospacedDigit().muted()
            }
            .padding(.top, 4)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
        .confirmationDialog("모든 데이터를 지울까요?", isPresented: $confirmingErase, titleVisibility: .visible) {
            Button("모두 지우기", role: .destructive) {
                AppReset.eraseEverything(store: store, profile: profile)
                navigator.myPath = []
                navigator.tab = .home
            }
            Button("취소", role: .cancel) {}
        } message: {
            Text("운동 \(store.sessions.count)개, 체성분 \(store.bodyCompositions.count)개, 스티커 \(store.ownedStickerIDs.count)장과 루틴, 메모, 프로필이 사라지고 되돌릴 수 없어요. 먼저 백업 파일을 만들어 두는 걸 권해요.")
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in restore(result) }
        .sheet(isPresented: $editingProfile) { ProfileEditView(store: store).environment(\.theme, theme).preferredColorScheme(theme.colorScheme) }
    }

    private var divider: some View { Divider().overlay(.primary.opacity(0.12)) }

    /// Reads a backup chosen in Files and merges it; says what was added, or what went wrong.
    private func restore(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let backup = try AppBackup.decode(Data(contentsOf: url))
            var summary = store.restore(backup)
            if profile.name.trimmingCharacters(in: .whitespaces).isEmpty, let name = backup.preferences?.profileName, !name.isEmpty {
                profile.name = name
                summary.settings = true
            }
            restoreMessage = summary.message
        } catch let error as BackupError {
            restoreMessage = error.errorDescription
        } catch {
            restoreMessage = "백업 파일을 읽지 못했어요. PokétGym에서 만든 .json 파일인지 확인해 주세요."
        }
    }

    /// A few related rows under a small heading.
    private func group(_ title: String, @ViewBuilder rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.pg(size: 12, weight: .bold)).muted().padding(.leading, 2)
            VStack(spacing: 0) { rows() }
                .buttonStyle(.plain)
                .pgCard(padding: 12)
        }
    }
}

/// Where the sticker art comes from.
struct ImageCreditsView: View {
    @Environment(\.theme) private var theme

    var body: some View {
        PGScreen {
            Text("이미지 출처").font(PGFont.question).padding(.top, 4)
            Text("스티커는 이미지 생성 AI로 만든 일러스트를 \(AppInfo.displayName)이 오려 낸 것이에요. 사진이 아니라서 따로 표시할 출처는 없어요.")
                .font(PGFont.caption).pgCard()
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
    }
}
