import SwiftUI

/// Month grid where each workout day carries the stickers earned that day. Two views:
/// - 자유: slightly tilted, overlapping like real stickers, day numbers on top;
/// - 정돈: one sticker fixed inside a stamp-edged tile per day, so the number is always readable.
struct StickerCalendar: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    let onSelect: (Date) -> Void
    @State private var month: Date
    @AppStorage("calendarTidy") private var tidy = false

    private let calendar = Calendar.current

    init(store: WorkoutStore, month: Date = .now, onSelect: @escaping (Date) -> Void) {
        self.store = store
        self.onSelect = onSelect
        _month = State(initialValue: month)
    }

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(month.formatted(.dateTime.month(.wide).locale(Locale(identifier: "en_US"))).uppercased().prefix(3))
                        .font(PGFont.display(20))
                    Text(month.formatted(.ko.year())).font(PGFont.label).muted()
                }
                Spacer()
                styleToggle
                HStack(spacing: 16) {
                    Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                        .accessibilityLabel("이전 달")
                    Button { shift(1) } label: { Image(systemName: "chevron.right") }
                        .accessibilityLabel("다음 달")
                }
                .font(.system(size: 14, weight: .bold)).opacity(0.6)
            }
            .padding(.horizontal, 6)
            HStack(spacing: 0) {
                ForEach(["일", "월", "화", "수", "목", "금", "토"], id: \.self) {
                    Text($0).font(.system(size: 10)).frame(maxWidth: .infinity).muted()
                }
            }
            grid
        }
        .pgCard(padding: 10)
    }

    private var grid: some View {
        let days = gridDays()
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 0) {
            ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                if let day {
                    DayCell(day: day, stickers: store.stickers(on: day), isToday: calendar.isDateInToday(day),
                            isFuture: day > .now && !calendar.isDateInToday(day), tidy: tidy)
                        .contentShape(Rectangle())
                        .onTapGesture { onSelect(day) }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(day.formatted(.ko.month().day()))
                        .accessibilityAddTraits(.isButton)
                } else {
                    Color.clear.frame(height: 46)
                }
            }
        }
    }

    /// 자유 / 정돈 switch, small enough to sit beside the month arrows.
    private var styleToggle: some View {
        HStack(spacing: 0) {
            ForEach([(false, "자유"), (true, "정돈")], id: \.0) { value, title in
                Button { withAnimation(.snappy) { tidy = value } } label: {
                    Text(title).font(.system(size: 11, weight: .bold)).lineLimit(1).fixedSize()
                        .padding(.horizontal, 9).frame(height: 24)
                        .foregroundStyle(tidy == value ? theme.onAccent : .primary.opacity(0.6))
                        .background { if tidy == value { Capsule().fill(theme.accentColor) } }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(tidy == value ? .isSelected : [])
            }
        }
        .padding(2)
        .background(.primary.opacity(0.1), in: Capsule())
        .padding(.trailing, 10)
        .accessibilityIdentifier("calendar.style")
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
    var tidy = false

    var body: some View {
        if tidy { stamp } else { free }
    }

    /// One sticker inside a perforated stamp; the number stays clear above it.
    private var stamp: some View {
        ZStack(alignment: .topLeading) {
            if let sticker = stickers.first {
                StampShape().fill(.primary.opacity(0.1))
                    .padding(.horizontal, 3).padding(.vertical, 1)
                Image(sticker.imageName).resizable().scaledToFit()
                    .padding(.horizontal, 7).padding(.top, 15).padding(.bottom, 4)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                if stickers.count > 1 {
                    Text("+\(stickers.count - 1)").font(.system(size: 8, weight: .black))
                        .padding(.horizontal, 3).padding(.vertical, 1)
                        .background(.primary.opacity(0.18), in: Capsule())
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        .padding(5)
                }
            }
            number.padding(.top, 3).padding(.leading, 6)
        }
        .frame(height: 46)
        .contentShape(Rectangle())
    }

    private var number: some View {
        Text("\(Calendar.current.component(.day, from: day))")
            .font(.system(size: 10, weight: .bold)).monospacedDigit()
            .padding(.horizontal, isToday ? 4 : 0)
            .foregroundStyle(isToday ? theme.onAccent : theme.cardText)
            .background(isToday ? AnyShapeStyle(theme.accentColor) : AnyShapeStyle(.clear), in: Capsule())
            .opacity(isFuture ? 0.4 : 1)
    }

    private var free: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            ZStack(alignment: .topLeading) {
                let shown = Array(stickers.prefix(3))
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, sticker in
                    let single = shown.count == 1
                    let size = single ? w * 0.84 : w * 0.62
                    let offset = single ? CGSize(width: w * 0.08, height: 4) : Self.offsets[index]
                    Image(sticker.imageName).resizable().scaledToFit()
                        .frame(width: size, height: size)
                        .rotationEffect(.degrees(Self.tilt(day: day, index: index)))
                        .shadow(color: .black.opacity(0.45), radius: 1.5, y: 1)
                        .offset(x: single ? offset.width : w * offset.width, y: single ? offset.height : 46 * offset.height)
                }
                Text("\(Calendar.current.component(.day, from: day))")
                    .font(.system(size: 10, weight: .bold)).monospacedDigit()
                    .padding(.horizontal, isToday ? 4 : 0)
                    .foregroundStyle(isToday ? theme.onAccent : theme.cardText)
                    .background(isToday ? AnyShapeStyle(theme.accentColor) : AnyShapeStyle(.clear), in: Capsule())
                    // A halo in the card color keeps the number readable on top of a sticker.
                    .shadow(color: stickers.isEmpty || isToday ? .clear : theme.cardColor, radius: 2)
                    .shadow(color: stickers.isEmpty || isToday ? .clear : theme.cardColor, radius: 1)
                    .opacity(isFuture ? 0.4 : 1)
                    .padding(.top, 1).padding(.leading, 3)
            }
        }
        .frame(height: 46)
        .contentShape(Rectangle())
    }

    /// Relative offsets (fraction of cell width / height) for 2 or 3 overlapping stickers.
    private static let offsets: [CGSize] = [.init(width: 0.02, height: 0.1), .init(width: 0.26, height: 0.24), .init(width: 0.1, height: 0.3)]

    static func tilt(day: Date, index: Int) -> Double {
        let d = Calendar.current.component(.day, from: day)
        return Double((d * 37 + index * 53) % 50) - 25
    }
}

/// Postage-stamp tile: a rounded rectangle with half-circle notches along the top and bottom edges.
struct StampShape: Shape {
    var notch: CGFloat = 2.2
    var pitch: CGFloat = 7

    func path(in rect: CGRect) -> Path {
        var holes = Path()
        let count = max(Int(rect.width / pitch), 1)
        let step = rect.width / CGFloat(count)
        for i in 0..<count {
            let x = rect.minX + step * (CGFloat(i) + 0.5)
            holes.addEllipse(in: CGRect(x: x - notch, y: rect.minY - notch, width: notch * 2, height: notch * 2))
            holes.addEllipse(in: CGRect(x: x - notch, y: rect.maxY - notch, width: notch * 2, height: notch * 2))
        }
        return Path(roundedRect: rect, cornerRadius: 3).subtracting(holes)
    }
}
