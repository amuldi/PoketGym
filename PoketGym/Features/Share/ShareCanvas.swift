import SwiftUI

/// The 9:16 card. Used live in the editor and, at a fixed size, to render the exported image.
struct ShareCanvas: View {
    let content: ShareContent
    let style: ShareStyle
    let photo: UIImage?
    let items: [ShareItem]
    var selection: UUID?
    var interactive = false
    var onSelect: (UUID?) -> Void = { _ in }
    var onMove: (UUID, CGPoint) -> Void = { _, _ in }

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            ZStack {
                background(w: w, h: h)
                ForEach(items) { item in
                    ShareItemView(item: item, content: content, style: style, photo: photo, width: w)
                        .overlay {
                            if interactive, selection == item.id {
                                RoundedRectangle(cornerRadius: 8).stroke(style.ink.opacity(0.8), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                                    .padding(-6)
                            }
                        }
                        .opacity(item.opacity)
                        .scaleEffect(item.scale)
                        .rotationEffect(.degrees(item.angle))
                        .position(x: item.position.x * w, y: item.position.y * h)
                        .modifier(ItemDrag(enabled: interactive, item: item, size: proxy.size, onSelect: onSelect, onMove: onMove))
                }
            }
            .overlay(alignment: .bottom) { ShareLogo(width: w, ink: style.ink).padding(.bottom, h * 0.035) }
            .frame(width: w, height: h)
            .clipped()
            .contentShape(Rectangle())
            .onTapGesture { if interactive { onSelect(nil) } }
        }
        .aspectRatio(9.0 / 16.0, contentMode: .fit)
    }

    @ViewBuilder
    private func background(w: CGFloat, h: CGFloat) -> some View {
        if let photo {
            let framed = items.contains { $0.kind == .polaroid }
            ZStack {
                Image(uiImage: photo).resizable().scaledToFill().frame(width: w, height: h).clipped()
                    .blur(radius: framed ? w * 0.06 : 0)
                Color.black.opacity(style.dim)
            }
        } else {
            style.plainBackground
        }
    }
}

private struct ItemDrag: ViewModifier {
    let enabled: Bool
    let item: ShareItem
    let size: CGSize
    let onSelect: (UUID?) -> Void
    let onMove: (UUID, CGPoint) -> Void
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
                            onMove(item.id, CGPoint(x: min(max(origin.x + value.translation.width / size.width, 0), 1),
                                                    y: min(max(origin.y + value.translation.height / size.height, 0), 1)))
                        }
                        .onEnded { _ in origin = nil }
                )
        } else {
            content
        }
    }
}

/// The wordmark that is always on the card.
struct ShareLogo: View {
    let width: CGFloat
    let ink: Color

    var body: some View {
        HStack(spacing: width * 0.02) {
            Image("Brand/logo").resizable().scaledToFill().frame(width: width * 0.075, height: width * 0.075).clipShape(Circle())
            Text(AppInfo.displayName).font(PGFont.script(width * 0.06))
        }
        .foregroundStyle(ink)
        .shadow(color: .black.opacity(0.3), radius: 3)
        .allowsHitTesting(false)
    }
}

/// One element, sized relative to the canvas width so the editor and the export match.
struct ShareItemView: View {
    let item: ShareItem
    let content: ShareContent
    let style: ShareStyle
    var photo: UIImage?
    let width: CGFloat

    private var ink: Color { style.ink }
    private var shadow: Color { .black.opacity(style.darkText ? 0 : 0.4) }

    var body: some View {
        switch item.kind {
        case .sticker(let sticker): stickerView(sticker)
        case .volume:
            VStack(spacing: width * 0.004) {
                Text(content.volumeLabel).font(.system(size: width * 0.04, weight: .semibold)).opacity(0.85)
                HStack(alignment: .firstTextBaseline, spacing: width * 0.012) {
                    Text(WeightUnit.current.display(content.volumeKg).formatted(.number.precision(.fractionLength(0)))).font(PGFont.display(width * 0.17))
                    Text(WeightUnit.current.symbol).font(.system(size: width * 0.06, weight: .bold))
                }
            }
            .foregroundStyle(ink).shadow(color: shadow, radius: 4, y: 1)
        case .stats:
            HStack(spacing: width * 0.08) { ForEach(content.stats) { stat($0) } }
                .shadow(color: shadow, radius: 4, y: 1)
        case .exercises:
            VStack(alignment: .leading, spacing: width * 0.018) {
                Text(content.linesTitle).font(.system(size: width * 0.032, weight: .semibold)).opacity(0.75)
                ForEach(content.lines.prefix(4)) { line in
                    HStack(spacing: width * 0.03) {
                        Text(line.name).font(.system(size: width * 0.04, weight: .bold)).lineLimit(1)
                        Spacer(minLength: width * 0.02)
                        Text(line.detail).font(.system(size: width * 0.032)).opacity(0.85).lineLimit(1)
                    }
                }
                if content.lines.count > 4 { Text("외 \(content.lines.count - 4)종목").font(.system(size: width * 0.032)).opacity(0.7) }
            }
            .frame(width: width * 0.8)
            .foregroundStyle(ink).shadow(color: shadow, radius: 4, y: 1)
        case .muscles:
            MuscleFigure(levels: content.levels, height: width * 0.5)
                .shadow(color: .black.opacity(0.25), radius: 6, y: 2)
        case .record:
            Text(content.recordText ?? "신기록").font(.system(size: width * 0.05, weight: .black))
                .foregroundStyle(ink)
                .padding(.horizontal, width * 0.035).padding(.vertical, width * 0.015)
                .overlay(Capsule().stroke(ink, lineWidth: 2))
                .shadow(color: shadow, radius: 4, y: 1)
        case .statsStrip: ShareStatsStrip(content: content, w: width, ink: ink).shadow(color: shadow, radius: 4, y: 1)
        case .bigNumber: ShareBigNumber(content: content, w: width, ink: ink).shadow(color: shadow, radius: 5, y: 1)
        case .receipt: ShareReceipt(content: content, w: width)
        case .masthead: ShareMasthead(content: content, w: width, ink: ink).shadow(color: shadow, radius: 4, y: 1)
        case .coverLines: ShareCoverLines(content: content, w: width, ink: ink).shadow(color: shadow, radius: 4, y: 1)
        case .polaroid: SharePolaroid(content: content, photo: photo, w: width)
        case .classicHeader: ShareClassicHeader(content: content, w: width, ink: ink).shadow(color: shadow, radius: 5, y: 1)
        case .workoutLog: ShareWorkoutLog(content: content, w: width, ink: ink).shadow(color: shadow, radius: 4, y: 1)
        case .heading: ShareHeading(content: content, w: width, ink: ink).shadow(color: shadow, radius: 4, y: 1)
        case .date:
            Text(content.dateText).font(.system(size: width * 0.04, weight: .bold)).foregroundStyle(ink)
                .shadow(color: shadow, radius: 4, y: 1)
        }
    }

    /// Picture and caption are cut out together: one white edge follows the outline of both.
    private func stickerView(_ sticker: ShareSticker) -> some View {
        DieCutSticker(sticker: sticker, width: width)
    }

    private func stat(_ stat: ShareContent.Stat) -> some View {
        VStack(spacing: 2) {
            Text(stat.title).font(.system(size: width * 0.03, weight: .semibold)).opacity(0.8)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(stat.value).font(PGFont.display(width * 0.085))
                if let unit = stat.unit { Text(unit).font(.system(size: width * 0.035, weight: .bold)) }
            }
        }
        .foregroundStyle(ink)
    }
}


/// A sticker: the picture with its caption right under it, and one solid white edge around both.
/// The edge is the same layout drawn as a flat white silhouette at points around a circle.
private struct DieCutSticker: View {
    let sticker: ShareSticker
    let width: CGFloat

    var body: some View {
        let radius = width * 0.02
        ZStack {
            ForEach(0..<72, id: \.self) { step in
                let angle = Double(step % 36) / 36 * 2 * .pi
                let r = step < 36 ? radius : radius * 0.55
                layout(silhouette: true).offset(x: CGFloat(cos(angle)) * r, y: CGFloat(sin(angle)) * r)
            }
            layout(silhouette: false)
        }
        .compositingGroup()
        .padding(width * 0.025)
        .shadow(color: .black.opacity(0.28), radius: width * 0.006, y: width * 0.005)
    }

    private func layout(silhouette: Bool) -> some View {
        VStack(spacing: -width * 0.022) {
            Group {
                if silhouette {
                    Image(sticker.imageName).renderingMode(.template).resizable().scaledToFit().foregroundStyle(.white)
                } else {
                    Image(sticker.imageName).resizable().scaledToFit()
                }
            }
            .frame(maxWidth: width * 0.5, maxHeight: width * 0.34)
            Text(sticker.caption).font(.system(size: width * 0.054, weight: .black))
                .foregroundStyle(silhouette ? Color.white : Color(white: 0.06))
                .lineLimit(1).minimumScaleFactor(0.5)
                .frame(maxWidth: width * 0.82)
        }
    }
}
