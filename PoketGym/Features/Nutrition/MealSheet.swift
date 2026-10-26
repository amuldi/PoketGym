import SwiftUI
import PhotosUI

/// Adds or edits one meal: tap the foods eaten (they add up), or type the numbers, and attach a photo.
/// Photo only is fine; the numbers can stay empty.
struct MealSheet: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(NutritionStore.self) private var nutrition
    let day: Date
    let editing: Meal?

    @State private var slot: MealSlot
    @State private var name: String
    @State private var kcal: String
    @State private var protein: String
    @State private var carbs: String
    @State private var fat: String
    @State private var photoFile: String?
    @State private var newPhoto: UIImage?
    @State private var pickedItem: PhotosPickerItem?
    @State private var choosingSource = false
    @State private var showingPicker = false
    @State private var showingCamera = false
    @State private var confirmingDelete = false
    @FocusState private var focused: Bool

    init(day: Date = .now, editing: Meal? = nil) {
        self.day = day
        self.editing = editing
        let m = editing?.macros
        _slot = State(initialValue: editing?.slot ?? MealSlot.current())
        _name = State(initialValue: editing?.name ?? "")
        _kcal = State(initialValue: m.map { $0.kcal == 0 ? "" : String($0.kcal) } ?? "")
        _protein = State(initialValue: m.map { $0.protein == 0 ? "" : String($0.protein) } ?? "")
        _carbs = State(initialValue: m.map { $0.carbs == 0 ? "" : String($0.carbs) } ?? "")
        _fat = State(initialValue: m.map { $0.fat == 0 ? "" : String($0.fat) } ?? "")
        _photoFile = State(initialValue: editing?.photoFile)
    }

    private var macros: Macros { Macros(kcal: Int(kcal) ?? 0, protein: Int(protein) ?? 0, carbs: Int(carbs) ?? 0, fat: Int(fat) ?? 0) }
    private var canSave: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty || !macros.isEmpty || newPhoto != nil || photoFile != nil }

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: PGMetric.gap + 4) {
                    Text(editing == nil ? "식사 기록" : "식사 수정").font(PGFont.question)
                    Text(day.formatted(.ko.month().day().weekday(.wide))).font(.pg(size: 13)).muted().padding(.top, -10)
                    PGSegment(options: MealSlot.allCases.map { ($0, $0.displayName) }, selection: $slot)
                    quickFoods
                    creatineChip
                    fields
                    photoRow
                    Button(action: save) {
                        Text(editing == nil ? "저장" : "수정 저장").font(.pg(size: 16, weight: .black))
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .foregroundStyle(theme.onActionFill).background(theme.actionFill, in: Capsule())
                    }
                    .buttonStyle(.plain).disabled(!canSave).opacity(canSave ? 1 : 0.4)
                    .accessibilityIdentifier("meal.save")
                    if editing != nil {
                        Button("이 식사 삭제", role: .destructive) { confirmingDelete = true }
                            .font(.pg(size: 13, weight: .bold)).frame(maxWidth: .infinity)
                    }
                }
                .padding(PGMetric.screenPadding)
                .foregroundStyle(theme.text)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .confirmationDialog("이 식사를 삭제할까요?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("삭제", role: .destructive) { if let editing { nutrition.delete(id: editing.id) }; dismiss() }
            Button("취소", role: .cancel) {}
        }
        .confirmationDialog("사진 추가", isPresented: $choosingSource) {
            if CameraPicker.isAvailable { Button("사진 찍기") { showingCamera = true } }
            Button("앨범에서 고르기") { showingPicker = true }
            Button("취소", role: .cancel) {}
        }
        .photosPicker(isPresented: $showingPicker, selection: $pickedItem, matching: .images)
        .fullScreenCover(isPresented: $showingCamera) { CameraPicker { newPhoto = $0; showingCamera = false }.ignoresSafeArea() }
        .onChange(of: pickedItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) { newPhoto = image }
                pickedItem = nil
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    // MARK: Parts

    private var quickFoods: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("자주 먹는 것").font(PGFont.section).muted()
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 2), spacing: 8) {
                ForEach(nutrition.quickFoods) { food in
                    Button { add(food) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(food.name).font(.pg(size: 13, weight: .bold)).lineLimit(1)
                            Text("\(food.macros.kcal)kcal  단백질 \(food.macros.protein)g").font(.pg(size: 11)).muted().lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).padding(12)
                        .background(.primary.opacity(0.1), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    /// Creatine is a check, not a food: it saves on tap.
    private var creatineChip: some View {
        let taken = nutrition.creatineTaken(on: day)
        let goal = nutrition.profile.map { NutritionCalculator.targets(for: $0, trained: true).creatine } ?? 5
        return Button { nutrition.setCreatine(!taken, on: day) } label: {
            HStack(spacing: 10) {
                Image(systemName: taken ? "checkmark.square.fill" : "square").font(.pg(size: 20))
                    .foregroundStyle(taken ? MacroColor.creatine : theme.text.opacity(0.5))
                Text("크레아틴 \(goal)g").font(.pg(size: 14, weight: .bold))
                Spacer()
                Text(taken ? "먹었어요" : "체크만 해요").font(.pg(size: 12)).muted()
            }
            .padding(12).background(.primary.opacity(0.1), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("meal.creatine")
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("직접 입력").font(PGFont.section).muted()
            TextField("음식 이름", text: $name)
                .font(.pg(size: 15)).focused($focused).submitLabel(.done)
                .padding(12).background(.primary.opacity(0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityIdentifier("meal.name")
            HStack(spacing: 8) {
                numberField("kcal", $kcal)
                numberField("단백질", $protein)
                numberField("탄수", $carbs)
                numberField("지방", $fat)
            }
        }
    }

    private func numberField(_ title: String, _ text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.pg(size: 11, weight: .bold)).muted()
            TextField("0", text: text).keyboardType(.numberPad).font(.pg(size: 16, weight: .bold)).monospacedDigit().focused($focused)
                .padding(.horizontal, 10).frame(minHeight: 40)
                .background(.primary.opacity(0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private var photoRow: some View {
        HStack(spacing: 12) {
            Button { choosingSource = true } label: {
                Group {
                    if let newPhoto {
                        Image(uiImage: newPhoto).resizable().scaledToFill()
                    } else if let photoFile, let image = nutrition.photo(photoFile) {
                        Image(uiImage: image).resizable().scaledToFill()
                    } else {
                        Image(systemName: "camera").font(.pg(size: 22)).muted()
                    }
                }
                .frame(width: 72, height: 72).clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(.primary.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: newPhoto == nil && photoFile == nil ? [5, 4] : []))
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("사진 추가")
            .accessibilityIdentifier("meal.photo")
            VStack(alignment: .leading, spacing: 2) {
                Text("사진으로 남기기").font(.pg(size: 14, weight: .bold))
                Text("달력에 같이 보여요. 사진은 이 기기에만 저장돼요.").font(.pg(size: 12)).muted()
            }
            if newPhoto != nil || photoFile != nil {
                Spacer(minLength: 0)
                Button { newPhoto = nil; photoFile = nil } label: { Image(systemName: "xmark.circle.fill").muted() }
                    .buttonStyle(.plain).accessibilityLabel("사진 지우기")
            }
        }
    }

    // MARK: Actions

    private func add(_ food: FoodPreset) {
        let m = macros + food.macros
        kcal = String(m.kcal); protein = String(m.protein); carbs = String(m.carbs); fat = String(m.fat)
        name = name.trimmingCharacters(in: .whitespaces).isEmpty ? food.name : name + " + " + food.name
    }

    private func save() {
        var file = photoFile
        if let newPhoto { file = nutrition.savePhoto(newPhoto) }
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        let title = trimmed.isEmpty ? (macros.isEmpty ? "\(slot.displayName) 사진" : slot.displayName) : trimmed
        if var meal = editing {
            meal.slot = slot; meal.name = title; meal.macros = macros; meal.photoFile = file
            nutrition.update(meal)
        } else {
            nutrition.add(Meal(date: Self.stamp(day), slot: slot, name: title, macros: macros, photoFile: file))
        }
        dismiss()
    }

    /// Today keeps the current time; another day gets the current time of day on that day.
    static func stamp(_ day: Date, now: Date = .now, calendar: Calendar = .current) -> Date {
        if calendar.isDate(day, inSameDayAs: now) { return now }
        let t = calendar.dateComponents([.hour, .minute], from: now)
        return calendar.date(bySettingHour: t.hour ?? 12, minute: t.minute ?? 0, second: 0, of: day) ?? day
    }
}
