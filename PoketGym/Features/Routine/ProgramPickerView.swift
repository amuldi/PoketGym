import SwiftUI

/// The program finder: a search field, then popular programs and one list per category. Each row
/// leads with a body model showing what the program works, then its split and exercise count.
struct ProgramPickerView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let store: WorkoutStore
    @State private var query = ""
    @State private var opened: TrainingProgram?
    @FocusState private var searchFocused: Bool
    /// Worked muscles per program, worked out once when the sheet opens.
    private let levels: [String: [Muscle: MuscleIntensity]]

    init(store: WorkoutStore) {
        self.store = store
        levels = Dictionary(uniqueKeysWithValues: ProgramCatalog.all.map { ($0.id, $0.muscleLevels(store.exercise(id:))) })
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ProgramSearchField(text: $query, focused: $searchFocused)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 26) {
                        if trimmedQuery.isEmpty {
                            section("인기 프로그램", ProgramCatalog.popular, id: "popular")
                            ForEach(TrainingProgram.Category.allCases, id: \.self) { category in
                                section(category.title, ProgramCatalog.programs(in: category), id: category.rawValue)
                            }
                        } else if results.isEmpty {
                            Text("‘\(trimmedQuery)’에 맞는 프로그램이 없어요")
                                .font(PGFont.body).muted()
                                .frame(maxWidth: .infinity).padding(.top, 40)
                        } else {
                            section("검색 결과 \(results.count)개", results, id: "results")
                        }
                    }
                    .padding(.horizontal, PGMetric.screenPadding)
                    .padding(.top, 16).padding(.bottom, 40)
                }
                .scrollDismissesKeyboard(.immediately)
            }
            .foregroundStyle(theme.text)
            .background(theme.bg.ignoresSafeArea())
            .navigationTitle("프로그램 찾기")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(theme.bg, for: .navigationBar)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("닫기") { dismiss() } } }
            .navigationDestination(item: $opened) { program in
                ProgramDetailView(program: program, levels: levels[program.id] ?? [:], store: store) { dismiss() }
            }
        }
        .presentationDetents([.large])
    }

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var results: [TrainingProgram] {
        // Programs named for the query first, then ones that only contain a matching exercise.
        ProgramCatalog.all
            .compactMap { program in program.searchRank(trimmedQuery) { store.exercise(id: $0)?.displayName }.map { (program, $0) } }
            .sorted { $0.1 < $1.1 }
            .map(\.0)
    }

    private func section(_ title: String, _ programs: [TrainingProgram], id: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(PGFont.title)
            VStack(spacing: 0) {
                ForEach(Array(programs.enumerated()), id: \.element.id) { index, program in
                    if index > 0 { Divider().overlay(.primary.opacity(0.1)).padding(.leading, 96) }
                    Button { opened = program } label: { row(program) }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("program.\(program.name)")
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 4)
            .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("programs.\(id)")
    }

    private func row(_ program: TrainingProgram) -> some View {
        HStack(spacing: 12) {
            MuscleFigure(levels: levels[program.id] ?? [:], sides: [.front, .back], height: 64)
                .frame(width: 84)
            VStack(alignment: .leading, spacing: 4) {
                Text(program.name).font(PGFont.bodyBold).lineLimit(1)
                Text("\(program.splitLabel) · \(program.exerciseCount)종목")
                    .font(.pg(size: 13, weight: .semibold)).muted()
            }
            Spacer(minLength: 4)
            PGChevron()
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }
}

/// Search field for programs, matching the exercise library's field.
private struct ProgramSearchField: View {
    @Binding var text: String
    var focused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").font(.pg(size: 15, weight: .bold)).opacity(0.5)
            TextField("프로그램, 부위, 장비 (예: 덤벨, 3분할)", text: $text)
                .font(.pg(size: 16, weight: .semibold))
                .focused(focused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .accessibilityIdentifier("program.search")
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
    }
}

/// One program: the body model large, its days with sets and reps, and the two ways to use it.
struct ProgramDetailView: View {
    @Environment(\.theme) private var theme
    let program: TrainingProgram
    let levels: [Muscle: MuscleIntensity]
    let store: WorkoutStore
    /// Closes the whole finder once the program is in use.
    let onDone: () -> Void
    @State private var confirmingReplace = false

    private static let dayNames = ["일", "월", "화", "수", "목", "금", "토"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                MuscleFigure(levels: levels, sides: [.front, .back], height: 190)
                    .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: 6) {
                    Text(program.name).font(PGFont.question)
                    Text("\(program.splitLabel) · \(program.exerciseCount)종목 · \(program.scheduleLabel)")
                        .font(.pg(size: 14, weight: .semibold)).muted()
                    Text(program.summary).font(PGFont.body).fixedSize(horizontal: false, vertical: true)
                    Text(scheduleDetail).font(PGFont.caption).muted()
                }
                VStack(spacing: 12) {
                    ForEach(Array(program.days.enumerated()), id: \.offset) { index, day in dayCard(index: index, day) }
                }
                VStack(spacing: 10) {
                    Button(store.routines.isEmpty ? "이 프로그램으로 시작" : "내 루틴을 이 프로그램으로 바꾸기") {
                        if store.routines.isEmpty { start() } else { confirmingReplace = true }
                    }
                    .buttonStyle(PGButtonStyle())
                    .accessibilityIdentifier("program.start")
                    if !store.routines.isEmpty {
                        Button("지금 루틴은 두고 \(program.days.count)개만 추가") {
                            store.addRoutines(from: program)
                            onDone()
                        }
                        .buttonStyle(PGButtonStyle(kind: .secondary))
                        .accessibilityIdentifier("program.add")
                    }
                }
            }
            .padding(PGMetric.screenPadding)
            .padding(.bottom, 24)
        }
        .foregroundStyle(theme.text)
        .background(theme.bg.ignoresSafeArea())
        .navigationTitle(program.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .confirmationDialog("\(program.name)로 바꿀까요?", isPresented: $confirmingReplace, titleVisibility: .visible) {
            Button("바꾸기") { start() }
            Button("취소", role: .cancel) {}
        } message: {
            Text("지금 루틴 \(store.routines.count)개가 이 프로그램으로 바뀌고 요일 계획도 새로 짜요. 지난 운동 기록은 그대로예요.")
        }
    }

    private func start() {
        store.applyProgram(program)
        onDone()
    }

    /// "월 수 금에 돌아가며" or "운동한 다음 날 하루 쉬어요".
    private var scheduleDetail: String {
        switch program.schedule {
        case .weekdays(let days):
            let names = [2, 3, 4, 5, 6, 7, 1].filter(days.contains).map { Self.dayNames[$0 - 1] }.joined(separator: " ")
            return program.days.count > 1 ? "\(names)에 순서대로 돌아가요" : "\(names)에 해요"
        case .rotation(let rest):
            if rest.allSatisfy({ $0 == 1 }) { return "요일 상관없이 하루 운동, 하루 휴식으로 순서대로 돌아가요" }
            let total = rest.reduce(0, +)
            return "요일 상관없이 \(program.days.count)일 운동 후 \(total)일 쉬어요"
        }
    }

    private func dayCard(index: Int, _ day: TrainingProgram.Day) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("\(index + 1)일차").font(.pg(size: 12, weight: .bold)).muted()
                Text(day.name).font(PGFont.bodyBold)
            }
            ForEach(day.items, id: \.self) { item in
                HStack {
                    Text(store.exercise(id: item.exerciseID)?.displayName ?? item.exerciseID)
                        .font(.pg(size: 14)).lineLimit(1)
                    Spacer(minLength: 8)
                    Text("\(item.sets)세트 × \(item.reps)회").font(.pg(size: 13, weight: .semibold)).monospacedDigit().muted()
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
    }
}
