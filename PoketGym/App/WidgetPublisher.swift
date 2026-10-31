import UIKit
import WidgetKit

/// Keeps the home-screen widgets in step with the store: writes the snapshot and the latest sticker's
/// picture into the App Group, then asks WidgetKit to redraw. Cheap enough to run on every change.
@MainActor
enum WidgetPublisher {
    static func publish(_ store: WorkoutStore, now: Date = .now) {
        guard store.isPersistent else { return }
        let calendar = Calendar.current
        let cutoff = calendar.date(byAdding: .day, value: -120, to: now) ?? now
        var byDay: [Date: Double] = [:]
        for session in store.sessions where session.date >= cutoff {
            byDay[calendar.startOfDay(for: session.date), default: 0] += session.volume
        }
        let unit = WeightUnit.current
        let latest = store.recentStickers(limit: 1).first
        let snapshot = WidgetSnapshot(
            days: byDay.map { WidgetSnapshot.Day(date: $0.key, kg: $0.value) }.sorted { $0.date < $1.date },
            lifetimeKg: store.lifetimeTotalKg, unitSymbol: unit.symbol, unitFactor: unit.display(1),
            latestSticker: latest.map { WidgetSnapshot.Sticker(name: $0.nameKo, kg: $0.kg, earned: store.firstEarnedDate(of: $0.id) ?? now) },
            todayRoutine: store.todayRoutine?.name)
        let previous = WidgetSnapshot.load()
        guard snapshot != previous else { return }
        snapshot.save()
        if latest?.nameKo != previous.latestSticker?.name, let url = WidgetSnapshot.stickerURL {
            if let latest, let image = UIImage(named: latest.thumbName), let png = image.pngData() {
                try? png.write(to: url, options: .atomic)
            } else {
                try? FileManager.default.removeItem(at: url)
            }
        }
        WidgetCenter.shared.reloadAllTimelines()
    }
}
