import PhotosUI
import SwiftUI

/// Edit the profile photo and name; the earned title is shown as the tagline.
struct ProfileEditView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(ProfileStore.self) private var profile
    let store: WorkoutStore
    @State private var pickerItem: PhotosPickerItem?

    var body: some View {
        @Bindable var profile = profile
        NavigationStack {
            ZStack {
                theme.bg.ignoresSafeArea()
                VStack(spacing: 22) {
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        ZStack(alignment: .bottomTrailing) {
                            ProfileAvatar(size: 120)
                            Image(systemName: "camera.fill").font(.system(size: 14, weight: .bold))
                                .frame(width: 36, height: 36)
                                .foregroundStyle(theme.onAccent).background(theme.accentColor, in: Circle())
                        }
                    }
                    .accessibilityLabel("프로필 사진 바꾸기")
                    if profile.photo != nil {
                        Button("사진 지우기") { profile.setPhoto(nil) }.font(.system(size: 13, weight: .bold)).muted()
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("이름").font(PGFont.label).muted()
                        TextField("이름", text: $profile.name)
                            .font(PGFont.title)
                            .padding(.horizontal, 14).frame(height: 50)
                            .background(theme.cardColor, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .foregroundStyle(theme.cardText)
                            .accessibilityIdentifier("profile.name")
                    }
                    if let title = store.earnedTitles.last {
                        HStack {
                            Text("대표 칭호").font(PGFont.label).muted()
                            Spacer()
                            Text(title.name).font(PGFont.bodyBold)
                        }
                    }
                    Spacer()
                }
                .padding(PGMetric.screenPadding)
                .foregroundStyle(theme.text)
            }
            .navigationTitle("프로필")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(theme.bg, for: .navigationBar)
            .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("완료") { dismiss() } } }
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) { profile.setPhoto(image) }
            }
        }
    }
}
