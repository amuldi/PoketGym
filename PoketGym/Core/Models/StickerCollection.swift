import Foundation

/// A themed set of stickers.
struct StickerCollection: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let stickerIDs: [String]

    func ownedCount(_ owned: Set<String>) -> Int {
        stickerIDs.filter(owned.contains).count
    }

    func progress(owned: Set<String>) -> (owned: Int, total: Int) {
        (ownedCount(owned), stickerIDs.count)
    }

    func isComplete(owned: Set<String>) -> Bool {
        stickerIDs.allSatisfy(owned.contains)
    }
}
