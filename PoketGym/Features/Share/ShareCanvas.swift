import SwiftUI

/// Lines shown while an element snaps: canvas fractions, vertical lines at `x`, horizontal at `y`.
struct ShareGuides: Equatable {
    var x: [CGFloat] = []
    var y: [CGFloat] = []
    var isEmpty: Bool { x.isEmpty && y.isEmpty }
}

/// The 9:16 card. Used live in the editor and, at a fixed size, to render the exported image.
struct ShareCanvas: View {
    let content: ShareContent
    let style: ShareStyle
    let photo: UIImage?
    let items: [ShareItem]
    var selection: UUID?
    var interactive = false
    /// Without a photo, say where the picture goes (editor only).
    var showsPhotoHint = false
    /// The element being turned that sits level right now; a line marks it.
    var levelItem: UUID?
    var onSelect: (UUID?) -> Void = { _ in }
    var onMove: (UUID, CGPoint) -> Void = { _, _ in }

    @State private var sizes: [UUID: CGSize] = [:]
    @State private var guides = ShareGuides()

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height, u = w / 360
            ZStack {
                background(w: w, h: h, u: u)
                if showsPhotoHint, photo == nil { photoHint(u) }
                ForEach(items) { item in
                    ShareItemView(item: item, content: content, style: style, photo: photo, u: u)
                        .onGeometryChange(for: CGSize.self) { $0.size } action: { sizes[item.id] = $0 }
                        .overlay {
                            if interactive, selection == item.id {
                                RoundedRectangle(cornerRadius: 8 * u).stroke(style.ink.opacity(0.8), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                                    .padding(-6 * u)
                            }
                        }
                        .opacity(item.opacity)
                        .scaleEffect(item.scale)
                        .rotationEffect(.degrees(item.angle))
                        .position(x: item.position.x * w, y: item.position.y * h)
                        .modifier(ItemDrag(enabled: interactive, item: item, size: proxy.size, onSelect: onSelect,
                                           onMove: { id, raw in
                                               let (point, found) = snap(id, raw, in: proxy.size)
                                               guides = found
                                               onMove(id, point)
                                           },
                                           onEnd: { guides = ShareGuides() }))
                }
                ShareLogo(u: u, ink: style.ink, onPhoto: photo != nil)
                    .position(x: w / 2, y: h - 37 * u)
                if interactive { guideLines(w: w, h: h) }
            }
            .frame(width: w, height: h)
            .clipped()
            .contentShape(Rectangle())
            .onTapGesture { if interactive { onSelect(nil) } }
        }
        .aspectRatio(9.0 / 16.0, contentMode: .fit)
        .sensoryFeedback(.alignment, trigger: guides) { _, new in !new.isEmpty }
    }

    /// The photo (blurred for the polaroid), the dim slider's shade, then the top and bottom gradients.
    private func background(w: CGFloat, h: CGFloat, u: CGFloat) -> some View {
        ZStack {
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill()
                    .frame(width: w, height: h)
                    .blur(radius: style.blurPhoto ? 20 * u : 0)
                    .scaleEffect(style.blurPhoto ? 1.1 : 1)
                    .clipped()
                Color.black.opacity(style.dim)
            } else {
                style.fill
            }
            VStack(spacing: 0) {
                gradient(alpha: style.shade.top.alpha, toward: .top).frame(height: style.shade.top.height * u)
                Spacer(minLength: 0)
                gradient(alpha: style.shade.bottom.alpha, toward: .bottom).frame(height: style.shade.bottom.height * u)
            }
        }
        .frame(width: w, height: h)
    }

    /// Darkest at the card edge, gone by the inner end; it eases out so there is no visible band.
    private func gradient(alpha: Double, toward edge: UnitPoint) -> some View {
        LinearGradient(stops: [.init(color: .black.opacity(alpha), location: 0), .init(color: .black.opacity(alpha * 0.65), location: 0.6),
                               .init(color: .black.opacity(0), location: 1)],
                       startPoint: edge, endPoint: edge == .top ? .bottom : .top)
    }

    private func photoHint(_ u: CGFloat) -> some View {
        VStack(spacing: 8 * u) {
            Image(systemName: "photo.badge.plus").font(.system(size: 34 * u, weight: .semibold))
            Text("사진을 넣어 보세요").font(.system(size: 13 * u, weight: .bold))
        }
        // Behind the card's pieces, faint enough not to fight the text drawn over it.
        .foregroundStyle(style.ink.opacity(0.25))
        .allowsHitTesting(false)
    }

    /// Snap lines in the muscle color; a dashed line through the element that sits level.
    private func guideLines(w: CGFloat, h: CGFloat) -> some View {
        ZStack {
            Path { path in
                for x in guides.x { path.move(to: CGPoint(x: x * w, y: 0)); path.addLine(to: CGPoint(x: x * w, y: h)) }
                for y in guides.y { path.move(to: CGPoint(x: 0, y: y * h)); path.addLine(to: CGPoint(x: w, y: y * h)) }
            }
            .stroke(Color.heat, lineWidth: 1)
            if let id = levelItem, let item = items.first(where: { $0.id == id }) {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: item.position.y * h)); path.addLine(to: CGPoint(x: w, y: item.position.y * h))
                }
                .stroke(Color.heat, style: StrokeStyle(lineWidth: 1, dash: [6, 4]))
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: Snapping

    /// Within this many points, an edge or center jumps onto the line.
    private static let reach: CGFloat = 6

    /// Moves `raw` onto the nearest line within reach: the card's center, the 24-point side margins,
    /// the top and bottom of the text area, and the edges and centers of the other elements.
    private func snap(_ id: UUID, _ raw: CGPoint, in size: CGSize) -> (CGPoint, ShareGuides) {
        guard let item = items.first(where: { $0.id == id }) else { return (raw, ShareGuides()) }
        let u = size.width / 360
        let center = CGPoint(x: raw.x * size.width, y: raw.y * size.height)
        let half = halfExtent(of: item)
        var xLines: [CGFloat] = [size.width / 2, 24 * u, size.width - 24 * u]
        var yLines: [CGFloat] = [size.height / 2, 84 * u, size.height - 72 * u]
        for other in items where other.id != id {
            let c = CGPoint(x: other.position.x * size.width, y: other.position.y * size.height)
            let e = halfExtent(of: other)
            xLines += e.map { [c.x - $0.width, c.x, c.x + $0.width] } ?? [c.x]
            yLines += e.map { [c.y - $0.height, c.y, c.y + $0.height] } ?? [c.y]
        }
        let (dx, gx) = Self.nearest(center.x, offsets: half.map { [-$0.width, 0, $0.width] } ?? [0], lines: xLines)
        let (dy, gy) = Self.nearest(center.y, offsets: half.map { [-$0.height, 0, $0.height] } ?? [0], lines: yLines)
        let point = CGPoint(x: min(max((center.x + dx) / size.width, 0), 1), y: min(max((center.y + dy) / size.height, 0), 1))
        return (point, ShareGuides(x: gx.map { [$0 / size.width] } ?? [], y: gy.map { [$0 / size.height] } ?? []))
    }

    /// Half the drawn size of an element that sits square (0°, 90°, 180°); nil when it is tilted,
    /// so only its center lines up.
    private func halfExtent(of item: ShareItem) -> CGSize? {
        guard let size = sizes[item.id] else { return nil }
        let turn = (item.angle.truncatingRemainder(dividingBy: 180) + 180).truncatingRemainder(dividingBy: 180)
        let scaled = CGSize(width: size.width * item.scale / 2, height: size.height * item.scale / 2)
        if turn < 1 || turn > 179 { return scaled }
        if abs(turn - 90) < 1 { return CGSize(width: scaled.height, height: scaled.width) }
        return nil
    }

    private static func nearest(_ value: CGFloat, offsets: [CGFloat], lines: [CGFloat]) -> (CGFloat, CGFloat?) {
        var best: (delta: CGFloat, line: CGFloat)?
        for offset in offsets {
            for line in lines {
                let delta = line - (value + offset)
                if abs(delta) <= reach, abs(delta) < abs(best?.delta ?? .infinity) { best = (delta, line) }
            }
        }
        return (best?.delta ?? 0, best?.line)
    }
}

private struct ItemDrag: ViewModifier {
    let enabled: Bool
    let item: ShareItem
    let size: CGSize
    let onSelect: (UUID?) -> Void
    let onMove: (UUID, CGPoint) -> Void
    let onEnd: () -> Void
    @State private var origin: CGPoint?

    func body(content: Content) -> some View {
        if enabled {
            content
                .onTapGesture { onSelect(item.id) }
                .gesture(
                    DragGesture(minimumDistance: 2)
                        .onChanged { value in
                            if origin == nil { origin = item.position; onSelect(item.id) }
                            guard let origin else { return }
                            onMove(item.id, CGPoint(x: origin.x + value.translation.width / size.width,
                                                    y: origin.y + value.translation.height / size.height))
                        }
                        .onEnded { _ in origin = nil; onEnd() }
                )
        } else {
            content
        }
    }
}

/// The handwritten wordmark on every card, small and centered at the bottom.
struct ShareLogo: View {
    let u: CGFloat
    let ink: Color
    var onPhoto = false

    var body: some View {
        Text(AppInfo.displayName).font(PGFont.script(15 * u)).lineLimit(1).fixedSize()
            .foregroundStyle(ink)
            .opacity(0.9)
            .shadow(color: .black.opacity(onPhoto ? 0.35 : 0), radius: 3)
            .allowsHitTesting(false)
    }
}

/// One element, sized relative to the canvas width so the editor and the export match.
struct ShareItemView: View {
    let item: ShareItem
    let content: ShareContent
    let style: ShareStyle
    /// The polaroid prints it; over it, white text gets a soft shadow to stay readable.
    var photo: UIImage?
    let u: CGFloat

    var body: some View {
        switch item.kind {
        case .sticker(let sticker):
            Image(sticker.imageName).resizable().scaledToFit().frame(width: 223 * u, height: 223 * u)
        case .receipt:
            ShareReceipt(content: content, u: u, hideWeight: style.hideWeight)
        case .polaroid:
            SharePolaroid(content: content, u: u, photo: photo, hideWeight: style.hideWeight)
        default:
            text.shadow(color: .black.opacity(photo != nil && !style.darkText ? 0.4 : 0), radius: 4 * u, y: 1)
        }
    }

    @ViewBuilder
    private var text: some View {
        switch item.kind {
        case .topDate: ShareTopDate(content: content, u: u, color: style.ink)
        case .stickerHeadline: ShareStickerHeadline(content: content, u: u, style: style)
        case .volumeScript: ShareVolumeScript(content: content, u: u, style: style)
        case .signature: ShareSignature(content: content, u: u, style: style)
        case .statsLine: ShareStatsLine(content: content, u: u, style: style)
        case .recordSummary: ShareRecordSummary(content: content, u: u, style: style)
        case .recordList: ShareRecordList(content: content, u: u, style: style)
        case .sticker, .receipt, .polaroid: EmptyView()
        }
    }
}
