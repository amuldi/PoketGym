import Foundation

/// A themed set of stickers. Completing it earns `title`; large sets also earn `halfTitle` at half.
struct StickerCollection: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let halfTitle: String?
    let title: String
    let stickerIDs: [String]

    /// Stickers needed for `halfTitle` (rounded up).
    var halfCount: Int { (stickerIDs.count + 1) / 2 }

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
