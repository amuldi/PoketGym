import SwiftUI

/// The month as a flat grid with no cell backing: one cell per day, the stickers earned that
/// day piled in it, today outlined. A sticker "stuck" from the result screen lands on today with a bounce.
struct StickerCalendar: View {
    @Environment(\.theme) private var theme
    @Environment(AppNavigator.self) private var navigator
    @Environment(NutritionStore.self) private var nutrition
    @AppStorage(NutritionSettings.enabledKey) private var nutritionEnabled = true
    let store: WorkoutStore
    let onSelect: (Date) -> Void
    @State private var month: Date
    /// Meal mode: each day shows its last meal photo instead of the sticker.
    @State private var mealMode = false
    @State private var landing = false

    private let calendar = Calendar.current
    /// Day cell width over height: below 1 makes the cells taller than wide.
    fileprivate static let cellRatio: CGFloat = 0.68

    init(store: WorkoutStore, month: Date = .now, onSelect: @escaping (Date) -> Void) {
        self.store = store
        self.onSelect = onSelect
        _month = State(initialValue: month)
        #if DEBUG
        _mealMode = State(initialValue: ProcessInfo.processInfo.environment["PG_MEALS"] == "1")
        #endif
    }

    var body: some View {
        VStack(spacing: 8) {
            header
            if nutritionEnabled && nutrition.profile != nil { modeSwitch }
            HStack(spacing: 3) {
                ForEach(Array(["일", "월", "화", "수", "목", "금", "토"].enumerated()), id: \.offset) { index, name in
                    Text(name).font(.pg(size: 11, weight: .bold)).frame(maxWidth: .infinity)
                        .foregroundStyle(index == 0 ? Color(hex: 0xE8665A) : theme.text.opacity(0.55))
                }
            }
            grid
        }
        .onAppear(perform: land)
        .onChange(of: navigator.stuckSticker) { _, _ in land() }
        .sensoryFeedback(.impact(weight: .medium), trigger: landing) { _, new in new }
    }

    /// "10월" (with the year only when it is not this year), the month's sticker count and the arrows.
    private var header: some View {
        let year = calendar.component(.year, from: month)
        let name = calendar.component(.month, from: month)
        let title = year == calendar.component(.year, from: .now) ? "\(name)월" : "\(year)년 \(name)월"
        return HStack(spacing: 8) {
            Text(title).font(.pg(size: 24, weight: .black))
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 4)
            streakLabel
            arrow("chevron.left", label: "이전 달") { shift(-1) }
            arrow("chevron.right", label: "다음 달") { shift(1) }
        }
    }

    /// 스티커 shows the stickers with three dots for the day's eating; 식단 shows the meal photos.
    private var modeSwitch: some View {
        HStack(spacing: 10) {
            Spacer(minLength: 0)
            if mealMode {
                Text("사진 · 빨간 점은 단백질 부족").font(.pg(size: 11)).muted()
            } else {
                HStack(spacing: 8) {
                    ForEach([("단백질", MacroColor.protein), ("칼로리", theme.text), ("크레아틴", MacroColor.creatine)], id: \.0) { item in
                        HStack(spacing: 3) { Circle().fill(item.1).frame(width: 6, height: 6); Text(item.0) }
                    }
                }
                .font(.pg(size: 11)).muted()
            }
            PGMiniSegment(options: [(false, "스티커"), (true, "식단")], selection: $mealMode)
                .accessibilityIdentifier("calendar.mode")
        }
    }

    private func arrow(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.pg(size: 13, weight: .bold))
                .frame(width: 34, height: 34)
                .background(.primary.opacity(0.12), in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, -5)
        .accessibilityLabel(label)
    }

    /// Consecutive training days up to today (or up to yesterday while today is still open); the flame lights from 2 days.
    private var streak: Int {
        var day = calendar.startOfDay(for: .now)
        if store.sessions(on: day).isEmpty { day = calendar.date(byAdding: .day, value: -1, to: day) ?? day }
        var count = 0
        while !store.sessions(on: day).isEmpty, count < 3650 {
            count += 1
            day = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        }
        return count
    }

    @ViewBuilder
    private var streakLabel: some View {
        let days = streak
        if days > 0 {
            HStack(spacing: 3) {
                if days >= 2 { Image(systemName: "flame.fill").foregroundStyle(theme.accentColor) }
                Text("\(days)일").monospacedDigit()
            }
            .font(.pg(size: 13, weight: .bold))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(days)일 연속 운동")
        }
    }

    private var grid: some View {
        let days = gridDays()
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 7), spacing: 3) {
            ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                if let day {
                    let isToday = calendar.isDateInToday(day)
                    DayCell(day: day, stickers: store.stickers(on: day), isToday: isToday,
                            isFuture: day > .now && !isToday, isSunday: index % 7 == 0,
                            eating: eating(on: day), mealMode: mealMode)
                        .scaleEffect(isToday && landing ? 1.3 : 1)
                        .zIndex(isToday ? 1 : 0)
                        .onTapGesture { onSelect(day) }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(day.formatted(.ko.month().day()))
                        .accessibilityAddTraits(.isButton)
                } else {
                    Color.clear.aspectRatio(Self.cellRatio, contentMode: .fit)
                }
            }
        }
    }

    /// What the cell shows of the day's eating; nothing while the feature is off or no goal is set.
    private func eating(on day: Date) -> DayCell.Eating? {
        guard nutritionEnabled, nutrition.profile != nil, day <= .now || calendar.isDateInToday(day) else { return nil }
        let status = nutrition.status(on: day, trained: !store.sessions(on: day).isEmpty)
        let photo = nutrition.lastPhotoMeal(on: day)?.photoFile.flatMap { nutrition.photo($0, side: 120) }
        return DayCell.Eating(status: status, photo: photo)
    }

    /// Bounce today's cell once when the result screen sent a sticker here.
    private func land() {
        guard navigator.stuckSticker != nil else { return }
        month = .now
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            withAnimation(.spring(response: 0.25, dampingFraction: 0.5)) { landing = true }
            try? await Task.sleep(for: .milliseconds(280))
            withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) { landing = false }
            navigator.stuckSticker = nil
        }
    }

    private func shift(_ delta: Int) {
        month = calendar.date(byAdding: .month, value: delta, to: month) ?? month
    }

    /// Leading blanks (Sunday first) followed by every day of the month.
    private func gridDays() -> [Date?] {
        guard let interval = calendar.dateInterval(of: .month, for: month),
              let count = calendar.range(of: .day, in: .month, for: month)?.count else { return [] }
        let blanks = calendar.component(.weekday, from: interval.start) - 1
        return Array(repeating: nil, count: blanks) + (0..<count).compactMap { calendar.date(byAdding: .day, value: $0, to: interval.start) }
    }
}

private struct DayCell: View {
    @Environment(\.theme) private var theme
    let day: Date
    let stickers: [Sticker]
    let isToday: Bool
    let isFuture: Bool
    let isSunday: Bool
    var eating: Eating?
    var mealMode = false

    struct Eating {
        let status: NutritionDayStatus
        let photo: UIImage?
    }

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            ZStack(alignment: .topLeading) {
                // Stickers earned the same day sit right on top of each other, the heaviest in front, each
                // tilted a little so the pile shows; the day sheet shows them all.
                let shown = Array(stickers.sorted { $0.kg > $1.kg }.prefix(3))

                ForEach(Array(shown.enumerated()).reversed(), id: \.offset) { index, sticker in
                    Image(sticker.imageName).resizable().scaledToFit()
                        .frame(width: w - 6, height: h - 14)
                        .rotationEffect(.degrees(Self.tilt(day: day, index: index)))
                        .shadow(color: .black.opacity(shown.count > 1 ? 0.35 : 0), radius: 1.5, y: 1)
                        .offset(x: 3, y: 11)
                        .opacity(mealMode ? 0 : 1)
                }
                if mealMode, let eating, eating.photo == nil, eating.status.hasMeals {
                    Image(systemName: "fork.knife").font(.pg(size: 15, weight: .bold)).foregroundStyle(theme.text.opacity(0.4))
                        .frame(width: w - 6, height: h - 18).offset(x: 3, y: 14)
                }
                if mealMode, let photo = eating?.photo {
                    Image(uiImage: photo).resizable().scaledToFill()
                        .frame(width: w - 6, height: h - 18).clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .offset(x: 3, y: 14)
                }
                Text("\(Calendar.current.component(.day, from: day))")
                    .font(.pg(size: 10, weight: .bold)).monospacedDigit()
                    .foregroundStyle(isSunday ? Color(hex: 0xE8665A) : theme.text.opacity(isToday ? 1 : 0.6))
                    .padding(.top, 3).padding(.leading, 4)
                    .opacity(isFuture ? 0.4 : 1)
            }
        }
        .aspectRatio(StickerCalendar.cellRatio, contentMode: .fit)
        .overlay(alignment: .bottom) { if !mealMode, let eating, !eating.status.isEmpty { dots(eating.status) } }
        .overlay(alignment: .topTrailing) {
            if mealMode, let eating, eating.status.hasMeals, !eating.status.proteinHit, !isToday {
                Circle().fill(MacroColor.fat).frame(width: 7, height: 7).padding(4)
            }
        }
        .overlay { if isToday { RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(theme.text, lineWidth: 2) } }
        .contentShape(Rectangle())
    }

    /// Protein, calories and creatine: lit when the day's goal was met.
    private func dots(_ s: NutritionDayStatus) -> some View {
        HStack(spacing: 2) {
            dot(s.proteinHit, MacroColor.protein)
            dot(s.kcalHit, theme.text)
            dot(s.creatine, MacroColor.creatine)
        }
        .padding(.bottom, 1)
    }

    private func dot(_ lit: Bool, _ color: Color) -> some View {
        Circle().fill(lit ? color : Color.primary.opacity(0.25)).frame(width: 5, height: 5)
    }

    static func tilt(day: Date, index: Int) -> Double {
        let d = Calendar.current.component(.day, from: day)
        return Double((d * 37 + index * 53) % 20) - 10
    }
}
