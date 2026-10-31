import SwiftUI

/// Fixes a finished workout (a mistyped weight, a set logged twice, the wrong day) or writes down one
/// that was never logged. Weights are typed in the user's unit and saved in kg.
struct SessionEditorView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let store: WorkoutStore
    /// The workout being fixed; nil writes a new one on `day`.
    let session: WorkoutSession?
    @State private var date: Date
    @State private var groups: [Group]
    @State private var picking = false
    @State private var error: String?

    /// For cardio the two fields hold minutes and km instead of weight and reps.
    struct Row: Identifiable, Equatable {
        var id = UUID()
        var weight: String
        var reps: String
        var isWarmup = false
        var isDrop = false
    }

    struct Group: Identifiable, Equatable {
        let exerciseID: String
        var rows: [Row]
        var id: String { exerciseID }
    }

    init(store: WorkoutStore, session: WorkoutSession?, day: Date) {
        self.store = store
        self.session = session
        let unit = WeightUnit.current
        if let session {
            _date = State(initialValue: session.date)
            _groups = State(initialValue: WorkoutStore.groupedByExercise(session.sets).map { group in
                Group(exerciseID: group.exerciseID, rows: group.sets.map {
                    $0.isCardio
                        ? Row(id: $0.id, weight: $0.durationSeconds.map { Self.text($0 / 60) } ?? "", reps: $0.distanceKm.map { Self.text($0) } ?? "")
                        : Row(id: $0.id, weight: Self.text(unit.display($0.weight)), reps: "\($0.reps)", isWarmup: $0.isWarmup, isDrop: $0.isDrop)
                })
            })
        } else {
            // A past day starts at 7 in the evening; today starts an hour ago.
            let calendar = Calendar.current
            let evening = calendar.date(bySettingHour: 19, minute: 0, second: 0, of: day) ?? day
            _date = State(initialValue: min(evening, Date.now.addingTimeInterval(-3600)))
            _groups = State(initialValue: [])
        }
    }

    private var unit: WeightUnit { .current }

    /// The exact value, never rounded for display: saving must not turn 102.5 into 103.
    static func text(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)).grouping(.never).locale(Locale(identifier: "en_US_POSIX")))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PGMetric.gap) {
                    DatePicker("시작 시각", selection: $date, in: ...Date.now, displayedComponents: [.date, .hourAndMinute])
                        .font(.pg(size: 15, weight: .bold))
                        .environment(\.locale, Locale(identifier: "ko_KR"))
                        .pgCard(padding: 14)
                    ForEach($groups) { $group in exerciseCard($group) }
                    Button { picking = true } label: {
                        PGIconLabel(title: "종목 추가", icon: .plus).font(PGFont.bodyBold)
                            .frame(maxWidth: .infinity).frame(height: 52)
                            .background(RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous)
                                .strokeBorder(.primary.opacity(0.25), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("editor.addExercise")
                    if session == nil {
                        Text("나중에 적은 운동도 기록과 분석에 모두 들어가요. 스티커는 앱에서 운동을 마칠 때만 붙어요.")
                            .font(.pg(size: 12)).muted()
                    }
                    if let error { Text(error).font(.pg(size: 13, weight: .bold)).foregroundStyle(.red) }
                }
                .padding(PGMetric.screenPadding)
                .foregroundStyle(theme.text)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(theme.bg.ignoresSafeArea())
            .navigationTitle(session == nil ? "운동 기록 추가" : "기록 수정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(theme.bg, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") { save() }.bold().disabled(groups.isEmpty).accessibilityIdentifier("editor.save")
                }
            }
            .sheet(isPresented: $picking) {
                ExercisePickerView(exercises: store.exercises, excludedIDs: Set(groups.map(\.exerciseID)), store: store) { exercise in
                    let last = store.lastSets(for: exercise.id).last
                    if exercise.isCardio {
                        groups.append(Group(exerciseID: exercise.id, rows: [Row(weight: last?.durationSeconds.map { Self.text($0 / 60) } ?? "30",
                                                                                reps: last?.distanceKm.map { Self.text($0) } ?? "")]))
                    } else {
                        let row = Row(weight: last.map { Self.text(unit.display($0.weight)) } ?? "", reps: last.map { "\($0.reps)" } ?? "10")
                        groups.append(Group(exerciseID: exercise.id, rows: [row, Row(weight: row.weight, reps: row.reps), Row(weight: row.weight, reps: row.reps)]))
                    }
                }
                .environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
            }
        }
        .presentationDetents([.large])
    }

    private func exerciseCard(_ group: Binding<Group>) -> some View {
        let exercise = store.exercise(id: group.wrappedValue.exerciseID)
        let cardio = exercise?.isCardio == true
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(exercise?.displayName ?? group.wrappedValue.exerciseID).font(.pg(size: 17, weight: .bold)).lineLimit(1)
                Spacer()
                Button(role: .destructive) { groups.removeAll { $0.id == group.wrappedValue.id } } label: {
                    Image(systemName: "trash").font(.pg(size: 14, weight: .bold)).frame(width: 40, height: 40)
                }
                .buttonStyle(.plain).foregroundStyle(.red)
                .accessibilityLabel("\(exercise?.displayName ?? "") 빼기")
            }
            HStack(spacing: 8) {
                Text("세트").frame(width: 34, alignment: .leading)
                Text(cardio ? "분" : unit.symbol).frame(maxWidth: .infinity)
                Text(cardio ? "km" : "회").frame(maxWidth: .infinity)
                Color.clear.frame(width: 40, height: 1)
            }
            .font(.pg(size: 11, weight: .bold)).muted()
            ForEach(Array(group.rows.enumerated()), id: \.element.id) { index, $row in
                HStack(spacing: 8) {
                    // 1 -> W (warm-up) -> D (drop) -> 1, as on the workout screen.
                    Button {
                        if row.isWarmup { row.isWarmup = false; row.isDrop = true } else if row.isDrop { row.isDrop = false } else { row.isWarmup = true }
                    } label: {
                        Text(row.isWarmup ? "W" : row.isDrop ? "D" : "\(index + 1)").font(PGFont.display(16)).frame(width: 34, height: 44, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .disabled(cardio)
                    .accessibilityLabel(row.isWarmup ? "워밍업 세트" : row.isDrop ? "드롭 세트" : "세트 \(index + 1)")
                    .accessibilityHint("눌러서 세트 종류 바꾸기")
                    field($row.weight, placeholder: cardio ? "30" : "0", keyboard: .decimalPad).accessibilityLabel(cardio ? "시간(분)" : "무게")
                    field($row.reps, placeholder: cardio ? "-" : "10", keyboard: cardio ? .decimalPad : .numberPad).accessibilityLabel(cardio ? "거리(km)" : "횟수")
                    Button { group.wrappedValue.rows.removeAll { $0.id == row.id } } label: {
                        Image(systemName: "minus.circle").font(.pg(size: 17)).frame(width: 40, height: 44)
                    }
                    .buttonStyle(.plain).opacity(0.6)
                    .accessibilityLabel("세트 \(index + 1) 빼기")
                }
            }
            Button {
                let last = group.wrappedValue.rows.last
                group.wrappedValue.rows.append(Row(weight: last?.weight ?? "", reps: last?.reps ?? "10"))
            } label: {
                PGIconLabel(title: "세트 추가", icon: .plus, size: 14).font(.pg(size: 14, weight: .bold))
                    .frame(maxWidth: .infinity).frame(height: 40).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .pgCard(padding: 14)
    }

    private func field(_ text: Binding<String>, placeholder: String, keyboard: UIKeyboardType) -> some View {
        TextField(placeholder, text: text)
            .keyboardType(keyboard)
            .multilineTextAlignment(.center)
            .font(PGFont.display(18)).monospacedDigit()
            .frame(maxWidth: .infinity).frame(height: 44)
            .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func save() {
        let original = Dictionary((session?.sets ?? []).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let shift = session.map { date.timeIntervalSince($0.date) } ?? 0
        var sets: [WorkoutSet] = []
        for group in groups {
            let cardio = store.exercise(id: group.exerciseID)?.isCardio == true
            for row in group.rows {
                if cardio {
                    let minutes = Double(row.weight.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)) ?? 0
                    let km = Double(row.reps.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
                    guard minutes > 0 || (km ?? 0) > 0 else {
                        error = "\(store.exercise(id: group.exerciseID)?.displayName ?? "") 시간이나 거리를 적어 주세요"
                        return
                    }
                    let when = original[row.id].map { $0.date.addingTimeInterval(shift) } ?? date.addingTimeInterval(Double(sets.count) * 120)
                    sets.append(WorkoutSet(id: row.id, exerciseID: group.exerciseID, weight: 0, reps: 1, date: when,
                                           durationSeconds: minutes > 0 ? minutes * 60 : nil, distanceKm: km.flatMap { $0 > 0 ? $0 : nil }))
                    continue
                }
                let weightText = row.weight.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
                guard let reps = Int(row.reps.trimmingCharacters(in: .whitespaces)), reps > 0 else {
                    error = "\(store.exercise(id: group.exerciseID)?.displayName ?? "") 횟수를 확인해 주세요"
                    return
                }
                guard let weight = weightText.isEmpty ? 0 : Double(weightText), weight >= 0 else {
                    error = "\(store.exercise(id: group.exerciseID)?.displayName ?? "") 무게를 확인해 주세요"
                    return
                }
                let old = original[row.id]
                // Kept sets move with the workout's new time; new ones follow two minutes apart.
                let when = old.map { $0.date.addingTimeInterval(shift) } ?? date.addingTimeInterval(Double(sets.count) * 120)
                sets.append(WorkoutSet(id: row.id, exerciseID: group.exerciseID, weight: unit.kg(from: weight), reps: reps,
                                       date: when, isWarmup: row.isWarmup, rpe: old?.rpe, isDrop: row.isDrop))
            }
        }
        guard !sets.isEmpty else { error = "세트를 하나 이상 넣어 주세요"; return }
        do {
            if let session {
                try store.updateSession(WorkoutSession(id: session.id, date: date, sets: sets))
            } else {
                try store.addPastSession(date: date, sets: sets)
            }
            dismiss()
        } catch WorkoutLogError.futureWorkout {
            error = "아직 오지 않은 시각이에요"
        } catch {
            self.error = "저장하지 못했어요. 값을 확인해 주세요."
        }
    }
}
