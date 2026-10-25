import SwiftUI

/// The month as a paper wall calendar: a light sheet hung on two binder rings, whatever the theme,
/// because stickers read most like real stickers on paper. Each workout day carries the stickers
/// earned that day, slightly tilted but kept inside their own cell so day numbers stay readable.
/// Today is circled in red. A sticker "stuck" from the result screen lands on today with a bounce.
struct StickerCalendar: View {
    @Environment(\.theme) private var theme
    @Environment(AppNavigator.self) private var navigator
    let store: WorkoutStore
    let onSelect: (Date) -> Void
    @State private var month: Date
    @State private var landing = false

    private let calendar = Calendar.current

    /// Paper colors, fixed in every theme.
    enum Paper {
        static let sheet = Color(hex: 0xF2EEE6)
        static let ink = Color(hex: 0x1C1B19)
        static let muted = Color(hex: 0x5C5850)
        static let red = Color(hex: 0xC2412F)
        static let rule = Color(hex: 0x1C1B19)
    }

    init(store: WorkoutStore, month: Date = .now, onSelect: @escaping (Date) -> Void) {
        self.store = store
        self.onSelect = onSelect
        _month = State(initialValue: month)
    }

    var body: some View {
        VStack(spacing: 10) {
            header
            HStack(spacing: 0) {
                ForEach(Array(["일", "월", "화", "수", "목", "금", "토"].enumerated()), id: \.offset) { index, name in
                    Text(name).font(.pg(size: 11.5, weight: .bold)).frame(maxWidth: .infinity)
                        .foregroundStyle(index == 0 ? Paper.red : Paper.muted)
                }
            }
            .padding(.bottom, 6)
            .overlay(alignment: .bottom) { Rectangle().fill(Paper.rule).frame(height: 1.5) }
            grid
        }
        .padding(.horizontal, 12).padding(.top, 20).padding(.bottom, 12)
        .background(Paper.sheet, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.4), radius: 12, y: 8)
        .overlay(alignment: .top) { rings }
        .padding(.top, 10)
        .environment(\.colorScheme, .light)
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
            Text(title).font(.pg(size: 26, weight: .black)).foregroundStyle(Paper.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 4)
            Text("스티커 \(stickerCount)장").font(.pg(size: 12, weight: .bold)).foregroundStyle(Paper.muted)
            arrow("chevron.left", label: "이전 달") { shift(-1) }
            arrow("chevron.right", label: "다음 달") { shift(1) }
        }
        .padding(.horizontal, 4)
    }

    private func arrow(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.pg(size: 13, weight: .bold)).foregroundStyle(Paper.ink)
                .frame(width: 34, height: 34)
                .background(Paper.ink.opacity(0.08), in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, -5)
        .accessibilityLabel(label)
    }

    /// Two binder rings the sheet hangs from.
    private var rings: some View {
        HStack {
            ForEach(0..<2, id: \.self) { _ in
                Capsule().fill(Color(hex: 0x3A3B3E)).frame(width: 12, height: 22)
                    .overlay(alignment: .bottom) { Capsule().fill(.black.opacity(0.35)).frame(height: 4) }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 70)
        .offset(y: -10)
        .accessibilityHidden(true)
    }

    private var stickerCount: Int {
        gridDays().compactMap { $0 }.reduce(0) { $0 + store.stickers(on: $1).count }
    }

    private var grid: some View {
        let days = gridDays()
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 0) {
            ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                let lastColumn = index % 7 == 6
                Group {
                    if let day {
                        let isToday = calendar.isDateInToday(day)
                        DayCell(day: day, stickers: store.stickers(on: day), isToday: isToday,
                                isFuture: day > .now && !isToday, isSunday: index % 7 == 0)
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
                // Ruled like a paper calendar: a line under each week, a fainter one between days.
                .overlay(alignment: .bottom) { Rectangle().fill(Paper.rule.opacity(0.12)).frame(height: 1) }
                .overlay(alignment: .trailing) { if !lastColumn { Rectangle().fill(Paper.rule.opacity(0.08)).frame(width: 1) } }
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
    typealias Paper = StickerCalendar.Paper
    let day: Date
    let stickers: [Sticker]
    let isToday: Bool
    let isFuture: Bool
    let isSunday: Bool

    static let height: CGFloat = 62

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            ZStack(alignment: .topLeading) {
                // One sticker per day keeps the month calm; the rest are counted, and the day sheet shows them all.
                if let sticker = stickers.first {
                    Image(sticker.imageName).resizable().scaledToFit()
                        .frame(width: w - 6, height: 38)
                        .rotationEffect(.degrees(Self.tilt(day: day, index: 0)))
                        .shadow(color: .black.opacity(0.28), radius: 1.5, y: 1.5)
                        .offset(x: 3, y: Self.height - 42)
                }
                number.padding(.top, 3).padding(.leading, 4)
                if stickers.count > 1 {
                    Text("+\(stickers.count - 1)").font(.pg(size: 9, weight: .black)).monospacedDigit()
                        .foregroundStyle(Paper.muted)
                        .frame(width: w - 4, alignment: .trailing)
                        .padding(.top, 5)
                }
            }
        }
        .frame(height: Self.height)
        .contentShape(Rectangle())
    }

    private var number: some View {
        Text("\(Calendar.current.component(.day, from: day))")
            .font(.pg(size: 11.5, weight: .bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            .foregroundStyle(isSunday ? Paper.red : Paper.ink)
            .frame(width: 22, height: 22)
            // Today is circled in red, like a pen mark on the paper.
            .overlay { if isToday { Circle().strokeBorder(Paper.red, lineWidth: 2) } }
            // A halo in the paper color keeps the number readable on top of a sticker.
            .shadow(color: stickers.isEmpty ? .clear : Paper.sheet, radius: 2)
            .opacity(isFuture ? 0.35 : 1)
    }

    static func tilt(day: Date, index: Int) -> Double {
        let d = Calendar.current.component(.day, from: day)
        return Double((d * 37 + index * 53) % 30) - 15
    }
}
