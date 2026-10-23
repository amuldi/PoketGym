import PhotosUI
import SwiftUI

/// Physical level from body composition: current grade, medals, history, and ways to add a measurement.
struct PhysicalLevelView: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    @State private var photoItem: PhotosPickerItem?
    @State private var editing: DraftItem?
    @State private var showingScanner = false
    @State private var isReading = false
    @State private var message: String?

    struct DraftItem: Identifiable {
        let id = UUID()
        var draft: BodyCompositionDraft
    }

    var body: some View {
        PGScreen {
            Text("피지컬").font(PGFont.question).padding(.top, 4)
            summaryCard
            BodyComparisonCard(store: store)
            inputCard
            medalsCard
            if !store.bodyCompositions.isEmpty { historyCard }
            Text("체지방률 점수(ACE 분류 기준)와 근육 점수(FFMI)의 평균입니다. \(AppInfo.displayName) 자체 점수이며 의학적 평가가 아닙니다.")
                .font(.pg(size: 11)).muted().padding(.top, 4)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
        // Each new measurement moves the four-week reminder.
        .onChange(of: store.bodyCompositions.first?.id) { _, _ in
            guard let latest = store.bodyCompositions.first?.date else { return }
            Task { await MeasurementReminder.schedule(after: latest) }
        }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task { await readPhoto(item) }
        }
        .fullScreenCover(isPresented: $showingScanner) {
            DocumentScannerView { data in Task { await read(data) } }
                .ignoresSafeArea()
        }
        .sheet(item: $editing) { item in
            BodyCompositionFormView(draft: item.draft) { try store.addBodyComposition($0) }
                .environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
    }

    // MARK: Cards

    @ViewBuilder
    private var summaryCard: some View {
        if let a = store.physicalAssessment {
            VStack(spacing: 12) {
                HStack(spacing: 16) {
                    Image(a.grade.imageName).resizable().scaledToFit().frame(width: 76)
                    VStack(alignment: .leading, spacing: 6) {
                        PGNumber(value: "\(a.score)", unit: "점", size: 44)
                        Text(a.grade.displayName).font(.pg(size: 12, weight: .black))
                            .padding(.horizontal, 12).padding(.vertical, 5)
                            .foregroundStyle(theme.onAccent).background(theme.accentColor, in: Capsule())
                    }
                    Spacer()
                }
                HStack(spacing: 8) {
                    scoreTile("체지방률", "\(a.composition.bodyFatPercent.formatted(.number.precision(.fractionLength(0...1))))", "%", score: Int(a.fatScore.rounded()))
                    scoreTile("근육(FFMI)", a.composition.ffmi.formatted(.number.precision(.fractionLength(1))), nil, score: Int(a.muscleScore.rounded()))
                }
            }
            .pgCard()
            .accessibilityElement(children: .contain)
            .accessibilityLabel("피지컬 \(a.score)점 \(a.grade.displayName)")
        } else {
            HStack(spacing: 14) {
                Image("Brand/silhouette").renderingMode(.template).resizable().scaledToFit().frame(width: 52, height: 70).foregroundStyle(.primary.opacity(0.18))
                VStack(alignment: .leading, spacing: 4) {
                    Text("체성분 측정 기록이 없어요").font(PGFont.bodyBold)
                    Text("입력하면 점수와 메달이 생겨요").font(.pg(size: 12)).muted()
                }
                Spacer()
            }
            .pgCard()
        }
    }

    /// The measurement itself large, its score small, so 17.7% never reads as "82".
    private func scoreTile(_ title: String, _ value: String, _ unit: String?, score: Int) -> some View {
        VStack(spacing: 4) {
            Text(title).font(PGFont.label).muted()
            PGNumber(value: value, unit: unit, size: 26)
            Text("점수 \(score)").font(.pg(size: 11)).monospacedDigit().muted()
        }
        .frame(maxWidth: .infinity).padding(.vertical, 10)
        .background(.primary.opacity(0.1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var inputCard: some View {
        VStack(spacing: 0) {
            PhotosPicker(selection: $photoItem, matching: .images) { InputRow(title: "결과지 사진 불러오기", icon: "photo.on.rectangle") }
            if DocumentScannerView.isSupported {
                Divider().overlay(.primary.opacity(0.12))
                Button { showingScanner = true } label: { InputRow(title: "결과지 스캔하기", icon: "doc.viewfinder") }
            }
            if HealthBodyCompositionReader.isAvailable {
                Divider().overlay(.primary.opacity(0.12))
                Button { importFromHealth() } label: { InputRow(title: "건강 앱에서 가져오기", icon: "heart.text.square") }
            }
            Divider().overlay(.primary.opacity(0.12))
            Button { editing = DraftItem(draft: prefilled(BodyCompositionDraft(source: .manual))) } label: { InputRow(title: "직접 입력", icon: "square.and.pencil") }
                .accessibilityIdentifier("physical.manual")
            if isReading {
                HStack { ProgressView(); Text("결과지를 읽는 중").font(.pg(size: 13)) }.padding(.top, 10)
            }
            if let message {
                Text(message).font(.pg(size: 12)).muted().frame(maxWidth: .infinity, alignment: .leading).padding(.top, 10)
            }
        }
        .buttonStyle(.plain)
        .pgCard(padding: 12)
    }

    private var medalsCard: some View {
        let earned = Set(store.earnedPhysicalGrades)
        // One row that scrolls sideways: nine big medals in a grid outweighed the score above them.
        return VStack(alignment: .leading, spacing: 10) {
            PGSectionHeader(title: "등급 메달", detail: "\(earned.count) / \(PhysicalGrade.allCases.count)")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(PhysicalGrade.allCases, id: \.self) { g in
                        VStack(spacing: 4) {
                            PhysicalMedalView(grade: g, earned: earned.contains(g)).frame(height: 64)
                            Text(g.displayName).font(.pg(size: 11, weight: .bold)).lineLimit(1).fixedSize()
                            Text("\(g.minScore)점").font(.pg(size: 10)).muted()
                        }
                        .frame(minWidth: 52)
                    }
                }
            }
        }
        .pgCard()
    }

    private var historyCard: some View {
        VStack(spacing: 0) {
            HStack { Text("측정 기록").font(PGFont.section); Spacer() }.padding(.bottom, 4)
            ForEach(store.bodyCompositions) { c in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(c.date.formatted(.ko.year().month().day())).font(.pg(size: 14, weight: .bold))
                        MetaLine([c.weightKg.kgText, "\(c.bodyFatPercent.formatted())%", c.source.displayName])
                    }
                    Spacer()
                    Text("\(PhysicalScorer.assess(c)?.score ?? 0)점").font(.pg(size: 14, weight: .bold)).monospacedDigit()
                    Button { store.deleteBodyComposition(id: c.id) } label: {
                        Image(systemName: "trash").font(.pg(size: 13)).opacity(0.5).frame(width: 36, height: 36)
                    }
                    .accessibilityLabel("기록 삭제")
                }
                .padding(.vertical, 5)
            }
        }
        .pgCard()
    }

    // MARK: Input handling

    private func prefilled(_ draft: BodyCompositionDraft) -> BodyCompositionDraft {
        var d = draft
        if d.sex == nil { d.sex = store.bodyCompositions.first?.sex }
        if d.heightCm == nil { d.heightCm = store.bodyCompositions.first?.heightCm }
        return d
    }

    private func readPhoto(_ item: PhotosPickerItem) async {
        defer { photoItem = nil }
        guard let data = try? await item.loadTransferable(type: Data.self) else {
            message = "사진을 불러오지 못했어요"
            return
        }
        await read(data)
    }

    private func read(_ data: Data) async {
        isReading = true
        message = nil
        let result = await Task.detached { try? SheetTextRecognizer.draft(fromImageData: data) }.value
        isReading = false
        guard let draft = result, !draft.isEmpty else {
            message = "결과지에서 숫자를 찾지 못했어요. 밝은 곳에서 전체가 보이게 다시 찍거나 직접 입력해 주세요"
            return
        }
        message = "읽은 값을 확인하고 틀린 값은 고쳐서 저장해 주세요"
        editing = DraftItem(draft: prefilled(draft))
    }

    private func importFromHealth() {
        Task {
            do {
                let draft = try await HealthBodyCompositionReader().latestDraft()
                if draft.isEmpty {
                    message = "건강 앱에 체성분 기록이 없어요"
                } else {
                    editing = DraftItem(draft: prefilled(draft))
                }
            } catch {
                message = "건강 앱 데이터를 읽지 못했어요"
            }
        }
    }
}

private struct InputRow: View {
    let title: String
    let icon: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.pg(size: 17)).frame(width: 24)
            Text(title).font(.pg(size: 15, weight: .semibold))
            Spacer()
            PGChevron()
        }
        .frame(minHeight: 46).contentShape(Rectangle())
    }
}

/// Review and correct a measurement (scanned, imported or typed) before saving.
struct BodyCompositionFormView: View {
    @Environment(\.theme) private var theme
    @State var draft: BodyCompositionDraft
    let onSave: (BodyComposition) throws -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date.now
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("성별", selection: $draft.sex) {
                        Text("남성").tag(BiologicalSex?.some(.male))
                        Text("여성").tag(BiologicalSex?.some(.female))
                    }
                    .pickerStyle(.segmented)
                    DatePicker("측정일", selection: $date, displayedComponents: .date)
                }
                Section {
                    field("키 (cm)", $draft.heightCm)
                    field("체중 (\(unit.symbol))", weight($draft.weightKg))
                    field("체지방률 (%)", $draft.bodyFatPercent)
                    if draft.bodyFatPercent == nil {
                        field("체지방량 (\(unit.symbol))", weight($draft.bodyFatMassKg))
                    }
                    field("골격근량 (\(unit.symbol), 선택)", weight($draft.skeletalMuscleKg))
                } footer: {
                    if draft.source == .scan {
                        Text("결과지에서 자동으로 읽은 값입니다. 결과지와 다르면 고쳐 주세요.")
                    }
                }
                if let c = draft.composition(date: date), let a = PhysicalScorer.assess(c) {
                    Section("미리 보기") {
                        LabeledContent("피지컬 점수", value: "\(a.score) / 100")
                        LabeledContent("등급", value: a.grade.displayName)
                    }
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }
            .scrollContentBackground(.hidden)
            .background(theme.bg)
            .navigationTitle("측정 결과 확인")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") {
                        guard let c = draft.composition(date: date) else {
                            errorMessage = "성별, 키, 체중, 체지방률(또는 체지방량)을 확인해 주세요."
                            return
                        }
                        do {
                            try onSave(c)
                            dismiss()
                        } catch {
                            errorMessage = "값이 범위를 벗어났어요."
                        }
                    }
                }
            }
        }
    }

    private var unit: WeightUnit { .current }

    /// A kg value typed and shown in the user's unit (one decimal); stored in kg as always.
    private func weight(_ kg: Binding<Double?>) -> Binding<Double?> {
        guard unit == .lb else { return kg }
        return Binding(get: { kg.wrappedValue.map { (unit.display($0) * 10).rounded() / 10 } },
                       set: { kg.wrappedValue = $0.map(unit.kg(from:)) })
    }

    private func field(_ title: String, _ value: Binding<Double?>) -> some View {
        LabeledContent(title) {
            TextField("-", value: value, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
        }
    }
}
