import SwiftUI

/// Sticker photo; a locked sticker is only its silhouette so you can see what is left to collect.
struct StickerImage: View {
    let sticker: Sticker
    var locked = false

    var body: some View {
        Group {
            if locked {
                // Light enough to make out the shape against the dark background, still clearly not yet owned.
                Image(sticker.imageName).renderingMode(.template).resizable().scaledToFit().foregroundStyle(.primary.opacity(0.24))
            } else {
                Image(sticker.imageName).resizable().scaledToFit()
            }
        }
        .accessibilityLabel(locked ? "잠긴 스티커" : sticker.nameKo)
    }
}
