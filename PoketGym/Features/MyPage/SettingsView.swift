import SwiftUI

struct SettingsView: View {
    @Environment(\.theme) private var theme
    @AppStorage(ThemeStorage.key) private var themeID = Theme.default.id
    @Environment(ProfileStore.self) private var profile
    let store: WorkoutStore
    @State private var editingProfile = false
    @AppStorage("restSeconds") private var restSeconds = 90
    @AppStorage(WeightUnit.storageKey) private var unitRaw = WeightUnit.kg.rawValue
    @AppStorage(StickerTitles.featuredKey) private var featuredID = ""
    @State private var importing = false
    @State private var restoreMessage: String?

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
                        Text(StickerTitles.featured(id: featuredID, earned: store.earnedTitles)?.name ?? "프로필 편집").font(.pg(size: 12)).muted()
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
                            Text(store.health == nil ? "연결 안 됨" : "연결됨").font(.pg(size: 13)).muted()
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
            group("화면") {
                NavigationLink { ThemePickerView() } label: {
                    PGRow("테마") {
                        HStack(spacing: 8) {
                            ThemeSwatch(option: theme)
                            Text(theme.name).font(.pg(size: 13, weight: .bold)).muted()
                            PGChevron()
                        }
                    }
                }
                .accessibilityIdentifier("settings.theme")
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
                NavigationLink { ImageCreditsView() } label: {
                    PGRow("이미지 출처") { PGChevron() }
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(EstimateDisclaimer.general).font(.pg(size: 11)).muted()
                Text("버전 \(appVersion)").font(.pg(size: 11)).monospacedDigit().muted()
            }
            .padding(.top, 4)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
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
            restoreMessage = store.restore(try AppBackup.decode(Data(contentsOf: url))).message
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
    @State private var showingAll = false

    private let columns = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]

    var body: some View {
        let others = Theme.all.filter { !Theme.recommendedIDs.contains($0.id) }
        PGScreen {
            Text("테마").font(PGFont.question).padding(.top, 4)
            // What the choice looks like, before leaving this page.
            ThemePreview(option: theme)
            // Six distinct looks first; the rest, many of them close variations, behind one button.
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(Theme.recommended) { option in themeChip(option) }
            }
            if showingAll || others.contains(where: { $0.id == themeID }) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("다른 테마").font(.pg(size: 12, weight: .bold)).muted()
                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(others) { option in themeChip(option) }
                    }
                }
            } else {
                Button { withAnimation(.snappy) { showingAll = true } } label: {
                    Text("테마 \(others.count)개 더 보기").font(.pg(size: 13, weight: .bold))
                        .frame(maxWidth: .infinity, minHeight: 38)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("theme.more")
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
                Text(option.name).font(.pg(size: 13, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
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

/// A small home card drawn in the given theme: background, card, a number and the start button.
struct ThemePreview: View {
    let option: Theme

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("오늘").font(.pg(size: 11, weight: .bold)).opacity(0.6)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(18_764.0.weightNumber).font(PGFont.display(26)).monospacedDigit()
                Text(WeightUnit.current.symbol).font(.pg(size: 11, weight: .bold)).opacity(0.6)
            }
            Text("가슴과 삼두 시작").font(.pg(size: 13, weight: .bold))
                .frame(maxWidth: .infinity).frame(height: 36)
                .foregroundStyle(option.onAccent)
                .background(option.accentColor, in: Capsule())
        }
        .foregroundStyle(option.cardText)
        .padding(14)
        .background(option.cardColor, in: RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
        .padding(14)
        .background(option.bg, in: RoundedRectangle(cornerRadius: PGMetric.cardRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: PGMetric.cardRadius, style: .continuous).stroke(.primary.opacity(0.15), lineWidth: 1))
        .animation(.snappy, value: option.id)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(option.name) 테마 미리보기")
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
