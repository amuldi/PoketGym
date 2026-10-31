import SwiftUI

extension Exercise {
    /// Muscles this exercise works, strongest first (e.g. "가슴, 삼두, 어깨").
    var muscleSummary: String {
        let names = contributions.sorted { $0.weight > $1.weight }.map(\.muscle.displayName)
        return names.isEmpty ? "부위 정보 없음" : names.joined(separator: ", ")
    }

    /// Body part and equipment in Korean, e.g. "가슴, 덤벨".
    var typeSummary: String {
        [ExerciseLabels.category(category), ExerciseLabels.equipment(equipment)].compactMap { $0 }.joined(separator: ", ")
    }
}

/// One search result line: name and muscles.
private struct ExerciseRow: View {
    let exercise: Exercise

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(exercise.displayName).font(.pg(size: 15, weight: .bold)).lineLimit(1)
                Text(exercise.muscleSummary).font(.pg(size: 12)).opacity(0.6).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

private extension View {
    /// Plain list on the theme background, used by the long exercise lists.
    func pgPlainList(_ theme: Theme) -> some View {
        listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(theme.bg)
            .foregroundStyle(theme.text)
            .listRowBackgroundClear()
    }

    func listRowBackgroundClear() -> some View { self }
}

/// Body-part chips under the search field; one tap narrows the list to that part.
struct BodyPartChips: View {
    @Environment(\.theme) private var theme
    @Binding var selection: BodyPart

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(BodyPart.allCases) { part in
                    Button { withAnimation(.snappy) { selection = part } } label: {
                        Text(part.rawValue).font(.pg(size: 14, weight: .bold)).lineLimit(1).fixedSize()
                            .padding(.horizontal, 16).frame(height: 36)
                            .foregroundStyle(selection == part ? theme.onAccent : theme.text)
                            .background(selection == part ? AnyShapeStyle(theme.accentColor) : AnyShapeStyle(Color.primary.opacity(0.1)), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selection == part ? .isSelected : [])
                    .accessibilityIdentifier("bodyPart.\(part.rawValue)")
                }
            }
            .padding(.horizontal, PGMetric.screenPadding).padding(.vertical, 8)
        }
        // The right edge fades so a cut-off chip reads as "more to the side", not as a mistake.
        .mask(LinearGradient(stops: [.init(color: .black, location: 0.88), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing))
        .background(theme.bg)
    }
}

/// Search field pinned above the list, always visible (not tucked behind a pull-down), with a clear button.
struct ExerciseSearchField: View {
    @Environment(\.theme) private var theme
    @Binding var text: String
    var focused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").font(.pg(size: 15, weight: .bold)).opacity(0.5)
            TextField("운동, 부위, 장비", text: $text)
                .font(.pg(size: 16, weight: .semibold))
                .focused(focused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .accessibilityIdentifier("exercise.search")
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").opacity(0.4).frame(width: 36, height: 36)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("검색어 지우기")
            }
        }
        .padding(.horizontal, 14).frame(minHeight: 46)
        .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.horizontal, PGMetric.screenPadding).padding(.top, 8)
        .background(theme.bg)
    }
}

struct ExerciseLibraryView: View {
    @Environment(\.theme) private var theme
    let exercises: [Exercise]
    /// With a store, each exercise's page shows how it has gone.
    var store: WorkoutStore? = nil
    /// Open with the keyboard up, for when the user came here to search.
    var autofocus = false
    @State private var query = ""
    @State private var part: BodyPart = .all
    @FocusState private var searching: Bool

    var body: some View {
        List(ExerciseSearch.filter(exercises.filter(part.contains), query: query)) { exercise in
            NavigationLink {
                ExerciseDetailView(exercise: exercise, store: store)
            } label: {
                ExerciseRow(exercise: exercise)
            }
            .listRowBackground(Color.clear)
            .listRowSeparatorTint(.primary.opacity(0.12))
        }
        .pgPlainList(theme)
        .scrollDismissesKeyboard(.immediately)
        .safeAreaInset(edge: .top, spacing: 0) {
            VStack(spacing: 0) { ExerciseSearchField(text: $query, focused: $searching); BodyPartChips(selection: $part) }
        }
        .onAppear { if autofocus { searching = true } }
        .navigationTitle("운동 라이브러리")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
    }
}

struct ExerciseDetailView: View {
    @Environment(\.theme) private var theme
    let exercise: Exercise
    var store: WorkoutStore? = nil

    var body: some View {
        PGScreen {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(exercise.displayName).font(.pg(size: 24, weight: .bold)).lineLimit(3)
                    if !exercise.typeSummary.isEmpty { MetaLine([exercise.typeSummary]) }
                }
                Spacer()
                MuscleFigure(levels: exercise.thumbnailLevels, height: 110)
            }
            .padding(.top, 4)
            if let store { ExerciseTrendCard(store: store, exerciseID: exercise.id) }
            VStack(spacing: 10) {
                Text("사용 부위").font(PGFont.label).muted().frame(maxWidth: .infinity, alignment: .leading)
                ForEach(exercise.contributions.sorted { $0.weight > $1.weight }, id: \.muscle) { c in
                    PGMeter(title: c.muscle.displayName, value: c.weight.formatted(.percent.precision(.fractionLength(0))), fraction: c.weight)
                }
            }
            .pgCard()
            Text("운동 데이터셋의 주동근과 보조근을 바탕으로 한 추정 가중치입니다. 실제 근활성도 측정값이 아닙니다.")
                .font(.pg(size: 11)).muted()
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
    }
}

/// Exercise picker presented as a sheet.
struct ExercisePickerView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let exercises: [Exercise]
    var excludedIDs: Set<String> = []
    /// With a store, the list ends in "직접 추가" for an exercise the library does not have.
    var store: WorkoutStore? = nil
    let onPick: (Exercise) -> Void
    @State private var query = ""
    @State private var part: BodyPart = .all
    @State private var creating = false
    @FocusState private var searching: Bool

    var body: some View {
        NavigationStack {
            let found = ExerciseSearch.filter(exercises.filter { !excludedIDs.contains($0.id) && part.contains($0) }, query: query)
            List {
                ForEach(found) { exercise in
                    Button {
                        onPick(exercise)
                        dismiss()
                    } label: {
                        ExerciseRow(exercise: exercise)
                    }
                    .listRowBackground(Color.clear)
                    .listRowSeparatorTint(.primary.opacity(0.12))
                }
                if store != nil {
                    Button { creating = true } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "plus.circle.fill").font(.pg(size: 18))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(query.isEmpty ? "찾는 종목이 없나요? 직접 추가" : "'\(query)' 직접 추가").font(.pg(size: 15, weight: .bold)).lineLimit(1)
                                Text("이름과 주로 쓰는 부위만 정하면 돼요").font(.pg(size: 12)).opacity(0.6)
                            }
                        }
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                    }
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("exercise.create")
                }
            }
            .pgPlainList(theme)
            .scrollDismissesKeyboard(.immediately)
            .safeAreaInset(edge: .top, spacing: 0) {
                VStack(spacing: 0) { ExerciseSearchField(text: $query, focused: $searching); BodyPartChips(selection: $part) }
            }
            .navigationTitle("종목 선택")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(theme.bg, for: .navigationBar)
            .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("닫기") { dismiss() } }
            }
            .sheet(isPresented: $creating) {
                if let store {
                    NewExerciseSheet(store: store, initialName: query) { exercise in
                        onPick(exercise)
                        dismiss()
                    }
                    .environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
                }
            }
        }
        .presentationDragIndicator(.visible)
    }
}

/// A user-made exercise: a name, the muscle it mainly works and the equipment.
struct NewExerciseSheet: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let store: WorkoutStore
    var initialName = ""
    let onCreated: (Exercise) -> Void
    @State private var name = ""
    @State private var muscle: Muscle?
    @State private var equipment = "barbell"
    @State private var error: String?
    @FocusState private var naming: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("이름").font(PGFont.section)
                        TextField("예: 해머 스트렝스 인클라인", text: $name)
                            .font(.pg(size: 17, weight: .semibold)).focused($naming).submitLabel(.done)
                            .padding(.horizontal, 14).frame(minHeight: 50)
                            .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .accessibilityIdentifier("newExercise.name")
                    }
                    chips("주로 쓰는 부위", Muscle.allCases.map { ($0.rawValue, $0.displayName) }, selected: muscle?.rawValue) { muscle = Muscle(rawValue: $0) }
                    chips("장비", CustomExercises.equipment.map { ($0.value, $0.label) }, selected: equipment) { equipment = $0 }
                    Text("분석에서는 고른 부위에만 부하가 쌓여요. 맨몸을 고르면 기록한 무게는 체중에 더한 무게로 봐요.")
                        .font(.pg(size: 12)).muted()
                    if let error { Text(error).font(.pg(size: 13, weight: .bold)).foregroundStyle(.red) }
                }
                .padding(PGMetric.screenPadding)
                .foregroundStyle(theme.text)
            }
            .background(theme.bg.ignoresSafeArea())
            .navigationTitle("종목 직접 추가")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(theme.bg, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("추가") { create() }.bold()
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || muscle == nil)
                        .accessibilityIdentifier("newExercise.save")
                }
            }
        }
        .onAppear { name = initialName; naming = initialName.isEmpty }
        .presentationDetents([.large])
    }

    private func chips(_ title: String, _ items: [(id: String, label: String)], selected: String?, pick: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(PGFont.section)
            FlowLayout(spacing: 8) {
                ForEach(items, id: \.id) { item in
                    let on = item.id == selected
                    Button { pick(item.id) } label: {
                        Text(item.label).font(.pg(size: 14, weight: .bold))
                            .padding(.horizontal, 14).frame(height: 36)
                            .foregroundStyle(on ? theme.onAccent : theme.text)
                            .background(on ? AnyShapeStyle(theme.accentColor) : AnyShapeStyle(Color.primary.opacity(0.1)), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }

    private func create() {
        guard let muscle else { return }
        do {
            let exercise = try store.addCustomExercise(name: name, muscle: muscle, equipment: equipment)
            dismiss()
            onCreated(exercise)
        } catch WorkoutLogError.duplicateExerciseName {
            error = "같은 이름의 종목이 이미 있어요. 목록에서 검색해 보세요."
        } catch {
            self.error = "이름을 입력해 주세요."
        }
    }
}
