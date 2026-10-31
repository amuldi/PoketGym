import SwiftUI
import WidgetKit

struct SnapshotEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

/// Reads the snapshot the app wrote. Redraws after midnight so "today" and the week move on their own.
struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry { SnapshotEntry(date: .now, snapshot: .sample) }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        let stored = WidgetSnapshot.load()
        completion(SnapshotEntry(date: .now, snapshot: context.isPreview && stored.days.isEmpty ? .sample : stored))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        let midnight = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: .now)) ?? .now.addingTimeInterval(3600)
        completion(Timeline(entries: [SnapshotEntry(date: .now, snapshot: WidgetSnapshot.load())], policy: .after(midnight.addingTimeInterval(60))))
    }
}

/// The week at a glance: this week's total, Monday-to-Sunday dots, the streak; on the medium size
/// also the newest sticker. Lock Screen: one line.
struct WeekWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "week", provider: SnapshotProvider()) { entry in
            WeekWidgetView(entry: entry).containerBackground(for: .widget) { Color(red: 0.05, green: 0.05, blue: 0.055) }
        }
        .configurationDisplayName("이번 주 운동")
        .description("이번 주 든 무게, 운동한 날, 연속 기록과 최근 스티커")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular])
    }
}

private struct WeekWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SnapshotEntry
    private var s: WidgetSnapshot { entry.snapshot }

    var body: some View {
        switch family {
        case .accessoryRectangular: rectangular
        case .accessoryCircular: circular
        case .systemMedium: medium
        default: small
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("이번 주").font(.system(size: 12, weight: .bold)).foregroundStyle(.white.opacity(0.6))
            Text(s.big(s.weekTotal(now: entry.date))).font(.system(size: 30, weight: .heavy, design: .rounded))
                .monospacedDigit().minimumScaleFactor(0.6).lineLimit(1).foregroundStyle(.white)
            Spacer(minLength: 0)
            dots
            streakLine
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var medium: some View {
        HStack(spacing: 14) {
            small
            VStack(spacing: 4) {
                if let image = Self.stickerImage {
                    Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 92)
                } else {
                    Image(systemName: "seal").font(.system(size: 40)).foregroundStyle(.white.opacity(0.3)).frame(maxHeight: 92)
                }
                Text(s.latestSticker?.name ?? "첫 스티커를 받아 보세요").font(.system(size: 12, weight: .bold)).lineLimit(1)
                    .minimumScaleFactor(0.7).foregroundStyle(.white)
                Text("누적 \(s.big(s.lifetimeKg * s.unitFactor))").font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.6))
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("이번 주 \(s.big(s.weekTotal(now: entry.date)))").font(.system(size: 15, weight: .bold)).lineLimit(1)
            Text(s.workedOutToday(now: entry.date) ? "오늘 운동 완료" : s.todayRoutine.map { "오늘 \($0)" } ?? "오늘 아직 운동 전")
                .font(.system(size: 12)).lineLimit(1)
            Text("\(s.streak(now: entry.date))일 연속").font(.system(size: 12)).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var circular: some View {
        let done = s.week(now: entry.date).filter { $0 }.count
        return Gauge(value: Double(done), in: 0...7) {
            Image(systemName: "dumbbell.fill")
        } currentValueLabel: {
            Text("\(done)").font(.system(size: 18, weight: .bold, design: .rounded))
        }
        .gaugeStyle(.accessoryCircularCapacity)
    }

    private var dots: some View {
        let week = s.week(now: entry.date)
        let today = (Calendar.current.component(.weekday, from: entry.date) + 5) % 7
        return HStack(spacing: 4) {
            ForEach(0..<7, id: \.self) { i in
                VStack(spacing: 3) {
                    Circle().fill(week[i] ? Color.white : Color.white.opacity(0.15)).frame(width: 12, height: 12)
                        .overlay { if i == today { Circle().stroke(Color.white, lineWidth: 1.5).frame(width: 16, height: 16) } }
                    Text(["월", "화", "수", "목", "금", "토", "일"][i]).font(.system(size: 8, weight: .semibold)).foregroundStyle(.white.opacity(0.5))
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var streakLine: some View {
        let streak = s.streak(now: entry.date)
        return HStack(spacing: 3) {
            if streak >= 2 { Image(systemName: "flame.fill").foregroundStyle(.orange) }
            Text(streak > 0 ? "\(streak)일 연속" : "오늘 시작해 볼까요").lineLimit(1)
        }
        .font(.system(size: 11, weight: .bold)).foregroundStyle(.white.opacity(0.8))
    }

    private static var stickerImage: UIImage? {
        WidgetSnapshot.stickerURL.flatMap { try? Data(contentsOf: $0) }.flatMap(UIImage.init(data:))
    }
}

extension WidgetSnapshot {
    /// For the widget gallery before anything is logged.
    static var sample: WidgetSnapshot {
        let calendar = Calendar.current
        let days = [0, 1, 3, 4].compactMap { calendar.date(byAdding: .day, value: -$0, to: calendar.startOfDay(for: .now)) }
            .map { WidgetSnapshot.Day(date: $0, kg: 4_200) }
        return WidgetSnapshot(days: days, lifetimeKg: 258_500, unitSymbol: "kg", unitFactor: 1,
                              latestSticker: .init(name: "아프리카코끼리", kg: 6_000, earned: .now), todayRoutine: "가슴과 삼두")
    }
}
