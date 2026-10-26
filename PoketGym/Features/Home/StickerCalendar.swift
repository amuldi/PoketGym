import SwiftUI

/// The month as a flat grid on the app's own surface: one square per day, the stickers earned that
/// day piled in it, today outlined. A sticker "stuck" from the result screen lands on today with a bounce.
struct StickerCalendar: View {
    @Environment(\.theme) private var theme
    @Environment(AppNavigator.self) private var navigator
    let store: WorkoutStore
    let onSelect: (Date) -> Void
    @State private var month: Date
    @State private var landing = false

    private let calendar = Calendar.current

    init(store: WorkoutStore, month: Date = .now, onSelect: @escaping (Date) -> Void) {
        self.store = store
        self.onSelect = onSelect
        _month = State(initialValue: month)
    }

    var body: some View {
        VStack(spacing: 8) {
            header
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
            Text("스티커 \(stickerCount)장").font(.pg(size: 12, weight: .bold)).muted()
            arrow("chevron.left", label: "이전 달") { shift(-1) }
            arrow("chevron.right", label: "다음 달") { shift(1) }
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

    private var stickerCount: Int {
        gridDays().compactMap { $0 }.reduce(0) { $0 + store.stickers(on: $1).count }
    }

    private var grid: some View {
        let days = gridDays()
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 7), spacing: 3) {
            ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                if let day {
                    let isToday = calendar.isDateInToday(day)
                    DayCell(day: day, stickers: store.stickers(on: day), isToday: isToday,
                            isFuture: day > .now && !isToday, isSunday: index % 7 == 0)
                        .scaleEffect(isToday && landing ? 1.3 : 1)
                        .zIndex(isToday ? 1 : 0)
                        .onTapGesture { onSelect(day) }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(day.formatted(.ko.month().day()))
                        .accessibilityAddTraits(.isButton)
                } else {
                    Color.clear.aspectRatio(1, contentMode: .fit)
                }
            }
        }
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

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            ZStack(alignment: .topLeading) {
                // Stickers earned the same day overlap like a small pile; the day sheet shows them all.
                let shown = Array(stickers.prefix(3))
                let step = shown.count > 1 ? (w - 6) * 0.2 : 0
                ForEach(Array(shown.enumerated()).reversed(), id: \.offset) { index, sticker in
                    Image(sticker.imageName).resizable().scaledToFit()
                        .frame(width: w - 6 - step * CGFloat(shown.count - 1), height: w - 14)
                        .rotationEffect(.degrees(Self.tilt(day: day, index: index)))
                        .offset(x: 3 + step * CGFloat(index), y: 11 - CGFloat(index) * 2)
                }
                Text("\(Calendar.current.component(.day, from: day))")
                    .font(.pg(size: 10, weight: .bold)).monospacedDigit()
                    .foregroundStyle(isSunday ? Color(hex: 0xE8665A) : theme.text.opacity(isToday ? 1 : 0.6))
                    .padding(.top, 3).padding(.leading, 4)
                    .opacity(isFuture ? 0.4 : 1)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .background(isFuture ? Color.clear : Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay { if isToday { RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(theme.text, lineWidth: 2) } }
        .contentShape(Rectangle())
    }

    static func tilt(day: Date, index: Int) -> Double {
        let d = Calendar.current.component(.day, from: day)
        return Double((d * 37 + index * 53) % 20) - 10
    }
}
