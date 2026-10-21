import SwiftUI

struct SettingsView: View {
    @Environment(\.theme) private var theme
    @AppStorage(ThemeStorage.key) private var themeID = Theme.default.id
    @Environment(ProfileStore.self) private var profile
    let store: WorkoutStore
    @State private var editingProfile = false
    @AppStorage(SurfaceStyle.storageKey) private var surfaceRaw = SurfaceStyle.flat.rawValue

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
                        Text(store.earnedTitles.last?.name ?? "프로필 편집").font(.system(size: 12)).muted()
                    }
                    Spacer()
                    PGChevron()
                }
                .pgCard(padding: 12)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settings.profile")
            VStack(spacing: 0) {
                NavigationLink { ReminderSettingsView(store: store) } label: {
                    PGRow("알림") { PGChevron() }
                }
                Divider().overlay(.primary.opacity(0.12))
                NavigationLink { DeviceSettingsView(store: store) } label: {
                    PGRow("기기 연결") {
                        HStack(spacing: 6) {
                            Text(store.health == nil ? "연결 안 됨" : "연결됨").font(.system(size: 13)).muted()
                            PGChevron()
                        }
                    }
                }
                Divider().overlay(.primary.opacity(0.12))
                NavigationLink { ThemePickerView() } label: {
                    PGRow("테마") {
                        HStack(spacing: 8) {
                            ThemeSwatch(option: theme)
                            Text(theme.name).font(.system(size: 13, weight: .bold)).muted()
                            PGChevron()
                        }
                    }
                }
                .accessibilityIdentifier("settings.theme")
                Divider().overlay(.primary.opacity(0.12))
                PGRow("화면 스타일") {
                    Picker("화면 스타일", selection: $surfaceRaw) {
                        ForEach(SurfaceStyle.allCases, id: \.rawValue) { Text($0.displayName).tag($0.rawValue) }
                    }
                    .pickerStyle(.segmented).frame(width: 130)
                    .accessibilityIdentifier("settings.surface")
                }
                Divider().overlay(.primary.opacity(0.12))
                NavigationLink { PhysicalLevelView(store: store) } label: {
                    PGRow("신체 정보") {
                        HStack(spacing: 6) {
                            if let date = store.bodyCompositions.first?.date {
                                Text(date.formatted(.ko.month().day())).font(.system(size: 13)).muted()
                            }
                            PGChevron()
                        }
                    }
                }
                Divider().overlay(.primary.opacity(0.12))
                NavigationLink { ExerciseLibraryView(exercises: store.exercises) } label: {
                    PGRow("운동 라이브러리") { PGChevron() }
                }
                Divider().overlay(.primary.opacity(0.12))
                NavigationLink { ImageCreditsView() } label: {
                    PGRow("이미지 출처") { PGChevron() }
                }
                Divider().overlay(.primary.opacity(0.12))
                PGRow("버전") { Text(appVersion).font(.system(size: 13)).muted() }
            }
            .buttonStyle(.plain)
            .pgCard(padding: 12)
            Text(EstimateDisclaimer.general).font(.system(size: 11)).muted().padding(.top, 4)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
        .sheet(isPresented: $editingProfile) { ProfileEditView(store: store).environment(\.theme, theme).preferredColorScheme(theme.colorScheme) }
    }
}

struct ThemeSwatch: View {
    let option: Theme
    var body: some View {
        HStack(spacing: 0) {
            Color(hex: option.background); Color(hex: option.card); Color(hex: option.accent); Color(hex: option.accent2)
        }
        .frame(width: 36, height: 18).clipShape(RoundedRectangle(cornerRadius: 5))
        .overlay(RoundedRectangle(cornerRadius: 5).stroke(.primary.opacity(0.25), lineWidth: 1))
    }
}

/// All themes on their own page so the settings list stays short.
struct ThemePickerView: View {
    @Environment(\.theme) private var theme
    @AppStorage(ThemeStorage.key) private var themeID = Theme.default.id

    var body: some View {
        PGScreen {
            Text("테마").font(PGFont.question).padding(.top, 4)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(Theme.all) { option in themeChip(option) }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
    }

    private func themeChip(_ option: Theme) -> some View {
        let selected = themeID == option.id
        return Button { themeID = option.id } label: {
            HStack(spacing: 8) {
                ThemeSwatch(option: option)
                Text(option.name).font(.system(size: 13, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10).frame(height: 38)
            .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay { if selected { RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(theme.cardBar, lineWidth: 2) } }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(option.name) 테마")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("theme.\(option.id)")
    }
}

/// Where the sticker photos come from; each sticker also shows its own credit.
struct ImageCreditsView: View {
    @Environment(\.theme) private var theme

    var body: some View {
        PGScreen {
            Text("이미지 출처").font(PGFont.question).padding(.top, 4)
            Text("스티커 사진은 위키미디어 커먼즈의 자유 라이선스 이미지이며 배경을 제거하는 등 수정했습니다. 각 스티커 화면 아래에서 작가와 라이선스를 볼 수 있어요.")
                .font(PGFont.caption).pgCard()
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
    }
}
