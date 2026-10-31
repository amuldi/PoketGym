import SwiftUI
import UIKit

/// Sticker photo; a locked sticker is only its silhouette so you can see what is left to collect.
/// Cells use the 256 px thumbnail; `full` is for big displays (detail, reveal).
struct StickerImage: View {
    let sticker: Sticker
    var locked = false
    var full = false

    var body: some View {
        let name = full ? sticker.imageName : sticker.thumbName
        Group {
            if locked {
                // Light enough to make out the shape against the dark background, still clearly not yet owned.
                StickerArt.image(name).renderingMode(.template).resizable().scaledToFit().foregroundStyle(.primary.opacity(0.24))
            } else {
                StickerArt.image(name).resizable().scaledToFit()
            }
        }
        .accessibilityLabel(locked ? "잠긴 스티커" : sticker.nameKo)
    }
}

/// Sticker bitmaps, decoded off the main thread ahead of the screen that shows them. A 512 px sticker costs
/// about 3 ms to decode, so a calendar or a record card decoding them on the way in dropped frames.
enum StickerArt {
    // NSCache is thread-safe; the compiler only cannot see it.
    nonisolated(unsafe) private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 80_000_000   // decoded bytes
        return cache
    }()

    /// The decoded image when it is ready, otherwise the catalog image (decoded when drawn).
    static func image(_ name: String) -> Image {
        if let ready = cache.object(forKey: name as NSString) { return Image(uiImage: ready) }
        return Image(name)
    }

    /// Decodes the named images in the background so they are ready when the screen builds.
    static func warm(_ names: [String]) {
        let pending = names.filter { cache.object(forKey: $0 as NSString) == nil }
        guard !pending.isEmpty else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            for name in pending {
                guard cache.object(forKey: name as NSString) == nil, let source = UIImage(named: name) else { continue }
                let ready = source.preparingForDisplay() ?? source
                cache.setObject(ready, forKey: name as NSString, cost: Int(ready.size.width * ready.size.height * 4))
            }
        }
    }

    static func warm(_ stickers: [Sticker], full: Bool) {
        warm(stickers.map { full ? $0.imageName : $0.thumbName })
    }
}
