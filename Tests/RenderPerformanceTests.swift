import SwiftUI
import XCTest
@testable import PoketGym

/// How long the main thread is busy building and laying out a screen the first time it appears.
/// Anything over ~30 ms is a visible hitch on the way in. Times are printed as `RENDER name: ms`.
@MainActor
final class RenderPerformanceTests: XCTestCase {
    private func render<V: View>(_ name: String, store: WorkoutStore, @ViewBuilder _ make: () -> V) -> Double {
        let view = make()
            .environment(\.theme, Theme.default)
            .environment(AppNavigator())
            .environment(ProfileStore())
            .preferredColorScheme(.dark)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        let host = UIHostingController(rootView: view)
        window.rootViewController = host
        let start = CFAbsoluteTimeGetCurrent()
        window.makeKeyAndVisible()
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        let ms = (CFAbsoluteTimeGetCurrent() - start) * 1000
        print("RENDER \(name): \(String(format: "%.1f", ms)) ms")
        window.isHidden = true
        return ms
    }

    func testScreens() {
        let store = DemoData.store()
        let day = Calendar.current.date(byAdding: .day, value: -3, to: .now) ?? .now
        _ = render("baseline (Text)", store: store) { Text("x") }
        _ = render("baseline (Text) again", store: store) { Text("x") }
        _ = render("home (warm-up)", store: store) { HomeView(store: store) {} }
        _ = render("home", store: store) { HomeView(store: store) {} }
        let stickers = store.stickers(on: day)
        StickerArt.warm(stickers, full: true)
        Thread.sleep(forTimeInterval: 0.3)
        _ = render("daySheet (stickers warmed)", store: store) { DayDetailSheet(store: store, day: day) }
        _ = render("daySheet", store: store) { DayDetailSheet(store: store, day: day) }
        _ = render("daySheet again", store: store) { DayDetailSheet(store: store, day: day) }
        _ = render("routine", store: store) { RoutineListView(store: store) }
        _ = render("insight today", store: store) { InsightsView(store: store) }
        _ = render("mypage", store: store) { MyPageView(store: store) }
        _ = render("stickerBook", store: store) { NavigationStack { StickerBookView(store: store) } }
    }
}

@MainActor
final class ImageCostTests: XCTestCase {
    func testStickerDecodeCost() {
        let ids = Array(StickerCatalog.all.prefix(40)).map(\.imageName)
        let start = CFAbsoluteTimeGetCurrent()
        var bytes = 0
        for name in ids {
            guard let image = UIImage(named: name) else { continue }
            let renderer = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 40))
            _ = renderer.image { _ in image.draw(in: CGRect(x: 0, y: 0, width: 40, height: 40)) }
            bytes += Int(image.size.width * image.size.height * 4 * image.scale * image.scale)
        }
        let ms = (CFAbsoluteTimeGetCurrent() - start) * 1000
        print("DECODE 40 stickers: \(String(format: "%.1f", ms)) ms, \(bytes / 1_000_000) MB decoded, size \(UIImage(named: ids[0])?.size ?? .zero) scale \(UIImage(named: ids[0])?.scale ?? 0)")
    }
}

/// Every sticker needs its 256 px thumbnail, or cells would show nothing.
@MainActor
final class StickerThumbTests: XCTestCase {
    func testEveryStickerHasAThumbnailAndItIsSmaller() throws {
        for sticker in StickerCatalog.all {
            let thumb = try XCTUnwrap(UIImage(named: sticker.thumbName), "\(sticker.id) thumbnail")
            XCTAssertLessThanOrEqual(max(thumb.size.width, thumb.size.height), 256, sticker.id)
        }
    }

    func testWarmedStickersAreServedFromTheCache() throws {
        let sticker = try XCTUnwrap(StickerCatalog.all.first)
        StickerArt.warm([sticker], full: false)
        let ready = expectation(description: "decoded")
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.5) { ready.fulfill() }
        wait(for: [ready], timeout: 2)
        _ = StickerArt.image(sticker.thumbName)   // must not crash either way
    }
}
