import PhotosUI
import SwiftUI

/// Edit the profile photo and name; the earned title is shown as the tagline.
struct ProfileEditView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(ProfileStore.self) private var profile
    let store: WorkoutStore
    @State private var pickerItem: PhotosPickerItem?
    @State private var sex: BiologicalSex?
    @State private var heightText = ""
    @State private var weightText = ""
    @State private var ageText = ""
    @State private var loaded: [String] = []

    var body: some View {
        @Bindable var profile = profile
        NavigationStack {
            ZStack {
                theme.bg.ignoresSafeArea()
                VStack(spacing: 22) {
                    // The label closure is not main-actor isolated, so the colors are read out here.
                    let (badgeInk, badgeFill) = (theme.onAccent, theme.accentColor)
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        ZStack(alignment: .bottomTrailing) {
                            ProfileAvatar(size: 120)
                            Image(systemName: "camera.fill").font(.pg(size: 14, weight: .bold))
                                .frame(width: 36, height: 36)
                                .foregroundStyle(badgeInk).background(badgeFill, in: Circle())
                        }
                    }
                    .accessibilityLabel("프로필 사진 바꾸기")
                    if profile.photo != nil {
                        Button("사진 지우기") { profile.setPhoto(nil) }.font(.pg(size: 13, weight: .bold)).muted()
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
                    bodySection
                    Spacer()
                }
                .padding(PGMetric.screenPadding)
                .foregroundStyle(theme.text)
            }
            .navigationTitle("프로필")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(theme.bg, for: .navigationBar)
            .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("완료") { saveBody(); dismiss() } } }
        }
        .onAppear(perform: loadBody)
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) { profile.setPhoto(image) }
            }
        }
    }

    // MARK: Body

    private var unit: WeightUnit { .current }

    /// Height, weight, age and sex for starting weights and strength levels; saved with "완료" when all three numbers are in range.
    private var bodySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("몸 정보").font(PGFont.label).muted()
            HStack(spacing: 8) {
                sexChoice("여자", .female)
                sexChoice("남자", .male)
                sexChoice("밝히지 않음", nil)
            }
            HStack(spacing: 8) {
                bodyField("키", text: $heightText, unit: "cm", decimals: false)
                bodyField("체중", text: $weightText, unit: unit.symbol, decimals: true)
                bodyField("만 나이", text: $ageText, unit: "세", decimals: false)
            }
            Text(bodyBasics == nil && !(heightText + weightText + ageText).isEmpty
                 ? "키 120~230cm, 체중 \(unit.number(30))~\(unit.number(250))\(unit.symbol), 나이 14~90세로 적으면 저장돼요"
                 : "시작 무게와 근력 등급 계산에만 써요")
                .font(.pg(size: 12)).muted().fixedSize(horizontal: false, vertical: true)
        }
    }

    private func sexChoice(_ title: String, _ value: BiologicalSex?) -> some View {
        let on = sex == value
        return Button { sex = value } label: {
            Text(title).font(.pg(size: 14, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity).frame(height: 40)
                .foregroundStyle(on ? theme.onAccent : theme.text)
                .background(on ? AnyShapeStyle(theme.accentColor) : AnyShapeStyle(Color.primary.opacity(0.08)), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func bodyField(_ label: String, text: Binding<String>, unit: String, decimals: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.pg(size: 12, weight: .bold))
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                TextField("—", text: text)
                    .keyboardType(decimals ? .decimalPad : .numberPad)
                    .font(PGFont.display(20)).monospacedDigit()
                    .onChange(of: text.wrappedValue) { _, new in
                        let clean = OnboardingView.sanitize(new, decimals: decimals)
                        if clean != new { text.wrappedValue = clean }
                    }
                    .accessibilityLabel(label)
                Text(unit).font(.pg(size: 12)).muted()
            }
            .padding(.horizontal, 12).frame(height: 46)
            .background(theme.cardColor, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .foregroundStyle(theme.cardText)
        }
    }

    /// The typed numbers as body basics, or nil while any is missing or out of range.
    private var bodyBasics: BodyBasics? {
        guard let height = Double(heightText), let weight = Double(weightText), let age = Int(ageText) else { return nil }
        let basics = BodyBasics(sex: sex, heightCm: height, weightKg: (unit.kg(from: weight) * 10).rounded() / 10, age: age)
        return basics.isPlausible ? basics : nil
    }

    private func loadBody() {
        guard let saved = store.bodyBasics else { return }
        sex = saved.sex
        heightText = saved.heightCm.formatted(.number.grouping(.never).precision(.fractionLength(0...1)))
        weightText = unit.number(saved.weightKg).replacingOccurrences(of: ",", with: "")
        ageText = String(saved.age)
        loaded = [heightText, weightText, ageText]
    }

    /// Saves only when something changed, so reopening in pounds does not nudge the stored kg.
    private func saveBody() {
        guard let bodyBasics, [heightText, weightText, ageText] != loaded || bodyBasics.sex != store.bodyBasics?.sex else { return }
        store.setBodyBasics(bodyBasics)
    }
}
