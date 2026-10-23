import SwiftUI

/// Month grid where each workout day carries the stickers earned that day, slightly tilted like
/// real stickers but always kept inside their own cell, so day numbers stay readable. Today is a
/// filled circle. A sticker "stuck" from the result screen lands on today with a small bounce.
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
            HStack(alignment: .firstTextBaseline) {
                Text(month.formatted(.dateTime.month(.wide).locale(Locale(identifier: "en_US"))).uppercased().prefix(3))
                    .font(PGFont.display(20))
                Text(String(calendar.component(.year, from: month))).font(.pg(size: 12, weight: .bold)).muted()
                Spacer()
                HStack(spacing: 18) {
                    Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                        .accessibilityLabel("이전 달")
                    Button { shift(1) } label: { Image(systemName: "chevron.right") }
                        .accessibilityLabel("다음 달")
                }
                .font(.pg(size: 14, weight: .bold)).opacity(0.6)
            }
            HStack(spacing: 0) {
                ForEach(["일", "월", "화", "수", "목", "금", "토"], id: \.self) {
                    Text($0).font(.pg(size: 10, weight: .semibold)).frame(maxWidth: .infinity).muted()
                }
            }
            grid
        }
        .pgCard()
        .onAppear(perform: land)
        .onChange(of: navigator.stuckSticker) { _, _ in land() }
        .sensoryFeedback(.impact(weight: .medium), trigger: landing) { _, new in new }
    }

    private var grid: some View {
        let days = gridDays()
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 2) {
            ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                if let day {
                    let isToday = calendar.isDateInToday(day)
                    DayCell(day: day, stickers: store.stickers(on: day), isToday: isToday,
                            isFuture: day > .now && !isToday)
                        .scaleEffect(isToday && landing ? 1.35 : 1)
                        .zIndex(isToday ? 1 : 0)
                        .contentShape(Rectangle())
                        .onTapGesture { onSelect(day) }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(day.formatted(.ko.month().day()))
                        .accessibilityAddTraits(.isButton)
                } else {
                    Color.clear.frame(height: DayCell.height)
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

    static let height: CGFloat = 48

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            ZStack(alignment: .topLeading) {
                // One sticker per day keeps the month calm; the rest are counted, and the day sheet shows them all.
                if let sticker = stickers.first {
                    Image(sticker.imageName).resizable().scaledToFit()
                        .frame(width: w - 10, height: 30)
                        .rotationEffect(.degrees(Self.tilt(day: day, index: 0)))
                        .shadow(color: .black.opacity(0.4), radius: 1.2, y: 1)
                        .offset(x: 5, y: 15)
                }
                number.padding(.top, 1).padding(.leading, 2)
                if stickers.count > 1 {
                    Text("+\(stickers.count - 1)").font(.pg(size: 9, weight: .bold)).monospacedDigit()
                        .padding(.horizontal, 3).frame(height: 13)
                        .background(theme.cardColor.opacity(0.9), in: Capsule())
                        // Kept inside its own cell, clear of the next day's number.
                        .frame(width: w - 4, height: Self.height - 4, alignment: .bottomTrailing)
                }
            }
        }
        .frame(height: Self.height)
        .contentShape(Rectangle())
    }

    private var number: some View {
        Text("\(Calendar.current.component(.day, from: day))")
            .font(.pg(size: 10, weight: .bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            .foregroundStyle(isToday ? theme.onAccent : theme.cardText)
            .frame(width: 20, height: 20)
            .background { if isToday { Circle().fill(theme.accentColor) } }
            // A halo in the card color keeps the number readable on top of a sticker.
            .shadow(color: stickers.isEmpty || isToday ? .clear : theme.cardColor, radius: 2)
            .opacity(isFuture ? 0.4 : 1)
    }

    static func tilt(day: Date, index: Int) -> Double {
        let d = Calendar.current.component(.day, from: day)
        return Double((d * 37 + index * 53) % 30) - 15
    }
}
