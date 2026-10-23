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

/// One search result line: front-body thumbnail, name, muscles.
private struct ExerciseRow: View {
    let exercise: Exercise

    var body: some View {
        HStack(spacing: 12) {
            MuscleFigure(levels: exercise.thumbnailLevels, sides: exercise.thumbnailSide, height: 44)
                .frame(width: 32)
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

struct ExerciseLibraryView: View {
    @Environment(\.theme) private var theme
    let exercises: [Exercise]
    @State private var query = ""
    @State private var part: BodyPart = .all

    var body: some View {
        List(ExerciseSearch.filter(exercises.filter(part.contains), query: query)) { exercise in
            NavigationLink {
                ExerciseDetailView(exercise: exercise)
            } label: {
                ExerciseRow(exercise: exercise)
            }
            .listRowBackground(Color.clear)
            .listRowSeparatorTint(.primary.opacity(0.12))
        }
        .pgPlainList(theme)
        .safeAreaInset(edge: .top, spacing: 0) { BodyPartChips(selection: $part) }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "운동, 부위, 장비")
        .navigationTitle("운동 라이브러리")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
    }
}

struct ExerciseDetailView: View {
    @Environment(\.theme) private var theme
    let exercise: Exercise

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
    let onPick: (Exercise) -> Void
    @State private var query = ""
    @State private var part: BodyPart = .all

    var body: some View {
        NavigationStack {
            List(ExerciseSearch.filter(exercises.filter { !excludedIDs.contains($0.id) && part.contains($0) }, query: query)) { exercise in
                Button {
                    onPick(exercise)
                    dismiss()
                } label: {
                    ExerciseRow(exercise: exercise)
                }
                .listRowBackground(Color.clear)
                .listRowSeparatorTint(.primary.opacity(0.12))
            }
            .pgPlainList(theme)
            .safeAreaInset(edge: .top, spacing: 0) { BodyPartChips(selection: $part) }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "운동, 부위, 장비")
            .navigationTitle("종목 선택")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(theme.bg, for: .navigationBar)
            .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("닫기") { dismiss() } }
            }
        }
        .presentationDragIndicator(.visible)
    }
}
