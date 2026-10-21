import SwiftUI
import UIKit

/// Name and photo of the user. Small preferences, so UserDefaults and one JPEG file.
@MainActor
@Observable
final class ProfileStore {
    var name: String {
        didSet { UserDefaults.standard.set(name, forKey: Self.nameKey) }
    }
    private(set) var photo: UIImage?

    private static let nameKey = "profileName"

    private static var photoURL: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.appendingPathComponent("profile.jpg")
    }

    init() {
        name = UserDefaults.standard.string(forKey: Self.nameKey) ?? ""
        photo = Self.photoURL.flatMap { try? Data(contentsOf: $0) }.flatMap(UIImage.init(data:))
    }

    /// Stores a square, downscaled copy; nil removes the photo.
    func setPhoto(_ image: UIImage?) {
        guard let url = Self.photoURL else { return }
        guard let image else {
            try? FileManager.default.removeItem(at: url)
            photo = nil
            return
        }
        let side: CGFloat = 512
        let shortest = min(image.size.width, image.size.height)
        let crop = CGRect(x: (image.size.width - shortest) / 2, y: (image.size.height - shortest) / 2, width: shortest, height: shortest)
        let square = UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { _ in
            image.draw(in: CGRect(x: -crop.minX * side / shortest, y: -crop.minY * side / shortest,
                                  width: image.size.width * side / shortest, height: image.size.height * side / shortest))
        }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? square.jpegData(compressionQuality: 0.85)?.write(to: url, options: .atomic)
        photo = square
    }

    var displayName: String { name.trimmingCharacters(in: .whitespaces).isEmpty ? "내 프로필" : name }
}

/// Round profile picture, or a person glyph until one is chosen.
struct ProfileAvatar: View {
    @Environment(ProfileStore.self) private var profile
    @Environment(\.theme) private var theme
    var size: CGFloat = 34

    var body: some View {
        Group {
            if let photo = profile.photo {
                Image(uiImage: photo).resizable().scaledToFill()
            } else {
                ZStack {
                    Circle().fill(.primary.opacity(0.14))
                    Image(systemName: "person.fill").font(.system(size: size * 0.5)).opacity(0.6)
                }
            }
        }
        .frame(width: size, height: size).clipShape(Circle())
        .overlay(Circle().stroke(.primary.opacity(0.2), lineWidth: 1))
        .accessibilityLabel("프로필")
    }
}
