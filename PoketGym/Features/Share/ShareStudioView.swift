import PhotosUI
import SwiftUI
import UIKit

/// Story card editor: pick a photo, place stickers and workout facts, then share the image.
struct ShareStudioView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let content: ShareContent
    let store: WorkoutStore

    enum Tab: String, CaseIterable, Identifiable {
        case template = "템플릿", photo = "사진", stickers = "스티커"
        var id: String { rawValue }
    }

    @State private var items: [ShareItem]
    @State private var style: ShareStyle
    @State private var photo: UIImage?
    @State private var selection: UUID?
    @State private var tab: Tab = .template
    @State private var template: ShareTemplate
    @State private var pickerItem: PhotosPickerItem?
    @State private var showingCamera = false
    @State private var exported: ExportedImage?
    @State private var gestureBase: (scale: CGFloat, angle: Double)?
    /// The angle shown while an element is being turned.
    @State private var turning: Double?
    /// The turned element when it sits exactly level (0°, 90°, 180°).
    @State private var levelItem: UUID?

    struct ExportedImage: Identifiable {
        let id = UUID()
        let image: UIImage
    }

    init(content: ShareContent, store: WorkoutStore) {
        self.content = content
        self.store = store
        // The sticker comparison is the card nobody else can make; without a sticker, the signature card.
        var start = content.stickers.isEmpty ? ShareTemplate.signature : .elephant
        var startPhoto: UIImage?
        #if DEBUG
        // Design review: PG_TEMPLATE=영수증 opens on that template, PG_PHOTO=/path/to.jpg sets a photo.
        let env = ProcessInfo.processInfo.environment
        if let name = env["PG_TEMPLATE"], let picked = ShareTemplate(rawValue: name) { start = picked }
        if let path = env["PG_PHOTO"] { startPhoto = UIImage(contentsOfFile: path) }
        #endif
        _template = State(initialValue: start)
        _photo = State(initialValue: startPhoto)
        _items = State(initialValue: start.items(stickers: content.stickers))
        _style = State(initialValue: start.style)
    }

    var body: some View {
        VStack(spacing: 10) {
            topBar
            ShareCanvas(content: content, style: style, photo: photo, items: items, selection: selection, interactive: true,
                        showsPhotoHint: template.showsPhotoHint, levelItem: levelItem,
                        onSelect: { selection = $0 }, onMove: move)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(.primary.opacity(0.15), lineWidth: 1))
                .overlay(alignment: .top) { angleBadge }
                .gesture(MagnifyGesture().simultaneously(with: RotateGesture())
                    .onChanged { value in
                        guard let id = selection, let index = items.firstIndex(where: { $0.id == id }) else { return }
                        if gestureBase == nil { gestureBase = (items[index].scale, items[index].angle) }
                        guard let base = gestureBase else { return }
                        if let m = value.first { items[index].scale = min(max(base.scale * m.magnification, 0.3), 3) }
                        if let r = value.second { turn(index, to: base.angle + r.rotation.degrees) }
                    }
                    .onEnded { _ in gestureBase = nil; turning = nil; levelItem = nil })
                .sensoryFeedback(.alignment, trigger: levelItem) { _, new in new != nil }
                .padding(.horizontal, 40)
            controls
        }
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { theme.bg.ignoresSafeArea() }
        .foregroundStyle(theme.text)
        .onChange(of: pickerItem) { _, new in loadPhoto(new) }
        .onChange(of: selection) { levelItem = nil }
        .sheet(isPresented: $showingCamera) {
            CameraPicker { image in photo = image; showingCamera = false }
                .ignoresSafeArea()
        }
        .sheet(item: $exported) { ActivityView(image: $0.image).presentationDetents([.medium, .large]) }
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack {
            Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 17, weight: .bold)) }
                .frame(width: 44, height: 44)
                .accessibilityLabel("닫기")
            Spacer()
            Text("공유 카드").font(PGFont.title)
            Spacer()
            Button(action: export) { Text("공유").font(.system(size: 16, weight: .bold)).foregroundStyle(theme.bgBar) }
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityIdentifier("share.export")
        }
        .padding(.horizontal, 8)
    }

    // MARK: Controls

    private var tabs: [Tab] { content.stickers.isEmpty ? [.template, .photo] : Tab.allCases }

    private var controls: some View {
        VStack(spacing: 8) {
            if let id = selection, let index = items.firstIndex(where: { $0.id == id }) {
                editBar(index)
            } else {
                PGSegment(options: tabs.map { ($0, $0.rawValue) }, selection: $tab)
                    .padding(.horizontal, PGMetric.screenPadding)
                panel.frame(height: 116, alignment: .top)
            }
        }
    }

    @ViewBuilder
    private var panel: some View {
        switch tab {
        case .photo: photoPanel
        case .template: templatePanel
        case .stickers: stickersPanel
        }
    }

    /// Album and camera share the full width as two large buttons; the shade slider shows once a photo is set.
    private var photoPanel: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                PhotosPicker(selection: $pickerItem, matching: .images) { bigButton("앨범", "photo.on.rectangle") }
                    .accessibilityIdentifier("share.album")
                Button { showingCamera = true } label: { bigButton("촬영", "camera.fill") }
                    .disabled(!UIImagePickerController.isSourceTypeAvailable(.camera))
                    .accessibilityIdentifier("share.camera")
                if photo != nil {
                    Button { photo = nil } label: { Image(systemName: "xmark").font(.system(size: 16, weight: .bold)).frame(width: 52, height: 52)
                        .background(.primary.opacity(0.1), in: RoundedRectangle(cornerRadius: 16, style: .continuous)) }
                        .accessibilityLabel("사진 빼기")
                }
            }
            if photo != nil {
                sliderRow("사진 어둡게", "circle.lefthalf.filled", value: $style.dim, range: 0...0.8)
            }
        }
        .padding(.horizontal, PGMetric.screenPadding)
    }

    private nonisolated func bigButton(_ title: String, _ symbol: String) -> some View {
        Label(title, systemImage: symbol).font(.system(size: 16, weight: .bold)).lineLimit(1)
            .frame(maxWidth: .infinity).frame(height: 52)
            .background(.primary.opacity(0.1), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    /// Live thumbnails of every template with the current photo; one tap applies it.
    private var templatePanel: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(ShareTemplate.allCases) { option in
                    Button { apply(option) } label: {
                        VStack(spacing: 5) {
                            ShareCanvas(content: content, style: previewStyle(option), photo: photo,
                                        items: option.items(stickers: content.stickers))
                                .frame(width: 54, height: 96)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(template == option ? theme.text : Color.primary.opacity(0.15), lineWidth: template == option ? 2 : 1))
                                .allowsHitTesting(false)
                            Text(option.rawValue).font(.system(size: 11, weight: .bold)).lineLimit(1).fixedSize()
                                .opacity(template == option ? 1 : 0.6)
                        }
                        // The thumbnail ignores touches (it is a live canvas), so give the whole tile a hit area;
                        // without it only the small name under the thumbnail responded.
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(option.rawValue) 템플릿")
                    .accessibilityAddTraits(template == option ? .isSelected : [])
                    .accessibilityIdentifier("share.template.\(option.rawValue)")
                }
                Button { style.darkText.toggle() } label: {
                    VStack(spacing: 5) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous).fill(style.darkText ? Color(white: 0.95) : Color(white: 0.1))
                            Text("Aa").font(.system(size: 20, weight: .black)).foregroundStyle(style.darkText ? Color.black : .white)
                        }
                        .frame(width: 54, height: 96)
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(.primary.opacity(0.15), lineWidth: 1))
                        Text(style.darkText ? "검정 글자" : "흰 글자").font(.system(size: 11, weight: .bold)).lineLimit(1).fixedSize()
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("share.textColor")
                Button { style.hideWeight.toggle() } label: {
                    VStack(spacing: 5) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous).fill(.primary.opacity(style.hideWeight ? 0.9 : 0.08))
                            Image(systemName: style.hideWeight ? "eye.slash.fill" : "scalemass.fill").font(.system(size: 20, weight: .bold))
                                .foregroundStyle(style.hideWeight ? theme.bg : theme.text)
                        }
                        .frame(width: 54, height: 96)
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(.primary.opacity(0.15), lineWidth: 1))
                        Text(style.hideWeight ? "무게 숨김" : "무게 보임").font(.system(size: 11, weight: .bold)).lineLimit(1).fixedSize()
                    }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(style.hideWeight ? .isSelected : [])
                .accessibilityIdentifier("share.hideWeight")
            }
            .padding(.horizontal, PGMetric.screenPadding)
        }
    }

    /// Only stickers earned in this workout can go on the card. Each tile says what it equals, since one workout
    /// can bring a few that look alike at this size.
    private var stickersPanel: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(content.stickers) { sticker in
                    Button { add(.sticker(sticker), scale: 0.6) } label: {
                        VStack(spacing: 5) {
                            Image(sticker.imageName).resizable().scaledToFit().frame(height: 62)
                            Text(sticker.caption).font(.system(size: 11, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .padding(8)
                        .frame(width: 96)
                        .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(sticker.caption) 추가")
                }
            }
            .padding(.horizontal, PGMetric.screenPadding)
        }
    }

    private func editBar(_ index: Int) -> some View {
        VStack(spacing: 6) {
            HStack {
                Text(items[index].kind.title).font(PGFont.bodyBold)
                Spacer()
                Button { items.move(fromOffsets: IndexSet(integer: index), toOffset: items.count) } label: { Image(systemName: "square.3.layers.3d.top.filled") }
                    .accessibilityLabel("맨 앞으로")
                Button(role: .destructive) { items.remove(at: index); selection = nil } label: { Image(systemName: "trash") }
                    .accessibilityLabel("삭제").padding(.leading, 14)
                Button { selection = nil } label: { Text("완료").font(.system(size: 15, weight: .bold)).foregroundStyle(theme.bgBar) }
                    .padding(.leading, 14)
            }
            HStack(spacing: 8) {
                Button { withAnimation(.snappy) { items[index].position.x = 0.5 } } label: { chip("가운데로", "align.horizontal.center") }
                    .accessibilityIdentifier("share.center")
                Button { withAnimation(.snappy) { items[index].angle = Self.level(items[index].angle) } } label: { chip("수평으로", "level") }
                    .accessibilityIdentifier("share.level")
                Spacer(minLength: 0)
            }
            .buttonStyle(.plain)
            // Size and angle are set by hand on the card: pinch to resize, twist to turn.
            Label("두 손가락으로 벌리면 크기, 돌리면 회전", systemImage: "hand.pinch").font(.system(size: 12, weight: .medium)).muted()
                .frame(maxWidth: .infinity, alignment: .leading)
            sliderRow("불투명도", "circle.dotted", value: Binding(get: { items[index].opacity }, set: { items[index].opacity = $0 }), range: 0.15...1)
        }
        .padding(.horizontal, PGMetric.screenPadding)
        .frame(height: 164, alignment: .top)
    }

    private func sliderRow(_ title: String, _ symbol: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        HStack(spacing: 10) {
            Label(title, systemImage: symbol).font(.system(size: 12, weight: .bold)).lineLimit(1).fixedSize().muted()
                .frame(width: 92, alignment: .leading)
            Slider(value: value, in: range).tint(theme.bgBar).accessibilityLabel(title)
        }
    }

    private nonisolated func chip(_ title: String, _ symbol: String) -> some View {
        Label(title, systemImage: symbol).font(.system(size: 13, weight: .bold)).lineLimit(1).fixedSize()
            .padding(.horizontal, 14).frame(height: 44)
            .background(.primary.opacity(0.1), in: Capsule())
    }

    // MARK: Actions

    private func apply(_ option: ShareTemplate) {
        template = option
        items = option.items(stickers: content.stickers)
        style = previewStyle(option)
        selection = nil
    }

    /// The template's own background and shading, keeping the text color and hidden weights picked so far.
    private func previewStyle(_ option: ShareTemplate) -> ShareStyle {
        var preview = option.style
        preview.darkText = style.darkText
        preview.hideWeight = style.hideWeight
        return preview
    }

    /// Within this many degrees of level, an element turning by hand settles exactly level.
    private static let levelReach = 4.0

    /// The nearest of 0°, ±90°, 180°.
    static func level(_ angle: Double) -> Double { (angle / 90).rounded() * 90 }

    /// Turns an element, settling it level when it comes close, and marks that with a line and a tap.
    private func turn(_ index: Int, to angle: Double) {
        let flat = Self.level(angle)
        let settled = abs(angle - flat) <= Self.levelReach
        items[index].angle = settled ? flat : angle
        turning = items[index].angle
        levelItem = settled ? items[index].id : nil
    }

    /// "0°" over the card while an element turns; heat colored when it sits level.
    @ViewBuilder
    private var angleBadge: some View {
        if let turning {
            let degrees = Int(turning.rounded())
            Text("\(degrees)°").font(.system(size: 13, weight: .black)).monospacedDigit()
                .foregroundStyle(levelItem != nil ? ShareTemplate.ink : theme.text)
                .padding(.horizontal, 12).frame(height: 28)
                .background(levelItem != nil ? Color.heat : theme.cardColor, in: Capsule())
                .padding(.top, 10)
                .allowsHitTesting(false)
                .accessibilityLabel("\(degrees)도")
        }
    }

    private func add(_ kind: ShareItem.Kind, scale: CGFloat = 1) {
        let item = ShareItem(kind: kind, position: CGPoint(x: 0.5, y: 0.5), scale: scale)
        items.append(item)
        selection = item.id
    }

    private func move(_ id: UUID, to point: CGPoint) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].position = point
    }

    private func loadPhoto(_ pickerItem: PhotosPickerItem?) {
        guard let pickerItem else { return }
        Task {
            guard let data = try? await pickerItem.loadTransferable(type: Data.self), let image = UIImage(data: data) else { return }
            photo = image.scaledDown(toLongSide: 1920)
        }
    }

    private func export() {
        selection = nil
        let canvas = ShareCanvas(content: content, style: style, photo: photo, items: items)
            .frame(width: 360, height: 640)
        let renderer = ImageRenderer(content: canvas)
        renderer.scale = 3
        if let image = renderer.uiImage { exported = ExportedImage(image: image) }
    }
}

private extension UIImage {
    func scaledDown(toLongSide side: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > side else { return self }
        let ratio = side / longest
        let target = CGSize(width: size.width * ratio, height: size.height * ratio)
        return UIGraphicsImageRenderer(size: target).image { _ in draw(in: CGRect(origin: .zero, size: target)) }
    }
}

private struct ActivityView: UIViewControllerRepresentable {
    let image: UIImage
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: [image], applicationActivities: nil) }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

private struct CameraPicker: UIViewControllerRepresentable {
    let onPick: (UIImage) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onPick: (UIImage) -> Void
        init(onPick: @escaping (UIImage) -> Void) { self.onPick = onPick }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { onPick(image) }
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { picker.dismiss(animated: true) }
    }
}
