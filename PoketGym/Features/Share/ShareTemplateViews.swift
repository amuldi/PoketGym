import SwiftUI
import UIKit

// Pieces used by the card templates. Every size is in design points of a 360-wide card times
// `u` (card width / 360), so the editor preview, the template thumbnails and the exported
// 1080x1920 image all look the same.

/// A kg total as a whole number in the user's unit; the card prints the unit next to it.
private func kgText(_ kg: Double) -> String { WeightUnit.current.display(kg).formatted(.number.precision(.fractionLength(0))) }
private var unitMark: String { WeightUnit.current.symbol }

/// Text blocks span the card minus a 24-point margin each side, so templates line up on one edge.
private func blockWidth(_ u: CGFloat) -> CGFloat { 312 * u }

private func mono(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font { .system(size: size, weight: weight, design: .monospaced) }

/// "58분 · 19세트 · 6,685kg", leaving the weight off when it is hidden.
private func statsParts(_ content: ShareContent, hideWeight: Bool) -> [String] {
    [content.minutes.map { "\($0)분" }, "\(content.setCount)세트", hideWeight ? nil : "\(kgText(content.volumeKg))\(unitMark)"].compactMap { $0 }
}

/// "2026.10.31", centered at the top.
struct ShareTopDate: View {
    let content: ShareContent
    let u: CGFloat
    let color: Color

    var body: some View {
        Text(content.dotDate).font(.system(size: 11 * u, weight: .medium)).tracking(1 * u).lineLimit(1).fixedSize()
            .foregroundStyle(color)
    }
}

/// "오늘 난, / 코끼리 / 한 마리를 / 들었다", with only the sticker's name in the accent color, set a
/// little heavier than the rest so the color does not read thinner than the white around it.
struct ShareStickerHeadline: View {
    let content: ShareContent
    let u: CGFloat
    let style: ShareStyle

    /// With `accentOnly`, everything but the accent word is clear: the same layout, drawn again
    /// a hair to the side, thickens just that word.
    private func headline(accentOnly: Bool = false) -> Text {
        let opener = content.isSummary ? "지금까지 난," : "오늘 난,"
        func plain(_ text: String) -> Text { accentOnly ? Text(text).foregroundColor(.clear) : Text(text) }
        let accent: String
        let rest: String
        if let sticker = content.stickers.first {
            (accent, rest) = (sticker.name, "\n\(sticker.countWords)\n들었다")
        } else if style.hideWeight {
            return accentOnly ? Text("") : Text("\(opener)\n\(content.dayTitle)\n끝냈다")
        } else {
            (accent, rest) = ("\(kgText(content.volumeKg))\(unitMark)", "\n들었다")
        }
        return plain("\(opener)\n") + Text(accent).foregroundColor(.heat) + plain(rest)
    }

    var body: some View {
        ZStack(alignment: .leading) {
            styled(headline())
            styled(headline(accentOnly: true)).offset(x: 0.9 * u)
        }
        .frame(width: blockWidth(u), alignment: .leading)
    }

    private func styled(_ text: Text) -> some View {
        text.font(.system(size: 28 * u, weight: .black)).tracking(-1 * u).lineSpacing(1 * u)
            .lineLimit(4).minimumScaleFactor(0.5)
            .foregroundStyle(style.ink)
            .frame(width: blockWidth(u), alignment: .leading)
    }
}

/// "6,685kg!" written by hand, with an arrow curving off toward the sticker.
struct ShareVolumeScript: View {
    let content: ShareContent
    let u: CGFloat
    let style: ShareStyle

    var body: some View {
        VStack(alignment: .leading, spacing: -2 * u) {
            Text(style.hideWeight ? "done!" : "\(kgText(content.volumeKg))\(unitMark)!")
                .font(PGFont.script(30 * u)).lineLimit(1).fixedSize()
                .rotationEffect(.degrees(-8))
            ScribbleArrow()
                .stroke(style.ink, style: StrokeStyle(lineWidth: 2.5 * u, lineCap: .round, lineJoin: .round))
                .frame(width: 96 * u, height: 46 * u)
                .padding(.leading, 55 * u)
        }
        .foregroundStyle(style.ink)
    }

    private struct ScribbleArrow: Shape {
        func path(in rect: CGRect) -> Path {
            let sx = rect.width / 96, sy = rect.height / 46
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy) }
            var path = Path()
            path.move(to: p(4, 6))
            path.addCurve(to: p(90, 26), control1: p(28, 40), control2: p(62, 44))
            path.move(to: p(78, 22)); path.addLine(to: p(91, 25)); path.addLine(to: p(85, 37))
            return path
        }
    }
}

/// "Chest Day" signed across the photo, underlined with one stroke of the accent color.
struct ShareSignature: View {
    let content: ShareContent
    let u: CGFloat
    let style: ShareStyle

    var body: some View {
        VStack(spacing: 2 * u) {
            Text(content.signature).font(PGFont.script(52 * u)).lineLimit(1).minimumScaleFactor(0.5)
                .frame(maxWidth: 300 * u)
                .rotationEffect(.degrees(-7))
            Swoosh().stroke(Color.heat, style: StrokeStyle(lineWidth: 4 * u, lineCap: .round))
                .frame(width: 170 * u, height: 14 * u)
                .rotationEffect(.degrees(-5))
        }
        .foregroundStyle(style.ink)
    }

    private struct Swoosh: Shape {
        func path(in rect: CGRect) -> Path {
            let sx = rect.width / 170, sy = rect.height / 14
            var path = Path()
            path.move(to: CGPoint(x: 4 * sx, y: 9 * sy))
            path.addCurve(to: CGPoint(x: 166 * sx, y: 6 * sy), control1: CGPoint(x: 50 * sx, y: 3 * sy), control2: CGPoint(x: 110 * sx, y: 2 * sy))
            return path
        }
    }
}

/// "58분 · 19세트 · 6,685kg" in small spaced type.
struct ShareStatsLine: View {
    let content: ShareContent
    let u: CGFloat
    let style: ShareStyle

    var body: some View {
        Text(statsParts(content, hideWeight: style.hideWeight).joined(separator: " · "))
            .font(.system(size: 11 * u, weight: .bold)).tracking(2 * u).lineLimit(1).fixedSize()
            .foregroundStyle(style.ink)
    }
}

// MARK: Receipt

/// A thermal-paper receipt for the session: real paper texture, a blade-cut top and bottom,
/// every exercise with its heaviest set, the total and a barcode.
struct ShareReceipt: View {
    let content: ShareContent
    let u: CGFloat
    let hideWeight: Bool
    private let ink = Color(hex: 0x2F2C29)
    private let limit = 5

    var body: some View {
        VStack(spacing: 0) {
            Text(AppInfo.displayName).font(PGFont.script(17 * u)).lineLimit(1).fixedSize()
            Text("WORKOUT RECEIPT").font(mono(6.5 * u)).tracking(2 * u).padding(.top, 3 * u)
            row(content.receiptDate, content.startClock ?? "").padding(.top, 8 * u)
            row(String(format: "NO.%04d", content.issue % 10_000), content.dayTitle)
            dashes
            ForEach(content.lines.prefix(limit)) { line in
                HStack(spacing: 4 * u) {
                    Text(line.name).font(.system(size: 8.5 * u, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7)
                    if line.isRecord {
                        Text("PR").font(mono(6 * u, .bold)).foregroundStyle(Color(hex: 0xF1EEE8))
                            .padding(.horizontal, 2 * u).background(ink)
                    }
                    Spacer(minLength: 6 * u)
                    Text(hideWeight ? "×\(line.bestReps)" : line.best).font(mono(8 * u)).lineLimit(1).fixedSize()
                }
                .frame(height: 12.5 * u)
            }
            if content.lines.count > limit {
                Text("외 \(content.lines.count - limit)종목").font(.system(size: 8 * u, weight: .medium))
                    .frame(maxWidth: .infinity, alignment: .leading).frame(height: 12.5 * u)
            }
            dashes
            row("SETS", "\(content.setCount)")
            if let minutes = content.minutes { row("TIME", "\(minutes) MIN") }
            VStack(spacing: 1 * u) { rule; rule }.padding(.vertical, 4 * u)
            HStack(alignment: .firstTextBaseline) {
                Text("TOTAL").font(mono(9 * u, .bold))
                Spacer(minLength: 6 * u)
                Text(hideWeight ? "\(content.setCount) SETS" : "\(kgText(content.volumeKg))\(unitMark)")
                    .font(mono(15 * u, .bold)).lineLimit(1).minimumScaleFactor(0.6)
            }
            Barcode(seed: content.issue * 10_000 + (Int(content.dotDate.filter(\.isNumber).suffix(4)) ?? 0))
                .fill(ink.opacity(0.88))
                .frame(width: 120 * u, height: 20 * u)
                .padding(.top, 9 * u)
            Text(content.receiptCode).font(mono(6 * u)).tracking(1.5 * u).lineLimit(1).fixedSize().padding(.top, 2 * u)
        }
        .foregroundStyle(ink)
        .opacity(0.9)
        .padding(EdgeInsets(top: 16 * u, leading: 13 * u, bottom: 16 * u, trailing: 13 * u))
        .frame(width: 160 * u)
        .background { paper }
    }

    private func row(_ left: String, _ right: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(left)
            Spacer(minLength: 6 * u)
            Text(right)
        }
        .font(mono(7.5 * u)).lineLimit(1).frame(height: 11 * u)
    }

    private var dashes: some View {
        DashLine().stroke(ink.opacity(0.75), style: StrokeStyle(lineWidth: 1 * u, dash: [3 * u, 2 * u]))
            .frame(height: 1 * u).padding(.vertical, 5 * u)
    }

    private var rule: some View { Rectangle().fill(ink.opacity(0.8)).frame(height: 1 * u) }

    /// The photographed paper, darker where it curls at the long edges.
    private var paper: some View {
        ZStack {
            Image("Share/receipt_paper").resizable().scaledToFill()
            LinearGradient(stops: [.init(color: .black.opacity(0.1), location: 0), .init(color: .clear, location: 0.18),
                                   .init(color: .clear, location: 0.82), .init(color: .black.opacity(0.1), location: 1)],
                           startPoint: .leading, endPoint: .trailing)
        }
        .clipShape(ReceiptEdge(tooth: 2.2 * u, depth: 1.6 * u))
        .compositingGroup()
        .shadow(color: .black.opacity(0.18), radius: 1.2 * u, y: 1 * u)
        .shadow(color: .black.opacity(0.35), radius: 6 * u, x: 2 * u, y: 4 * u)
    }

    private struct DashLine: Shape {
        func path(in rect: CGRect) -> Path {
            var p = Path(); p.move(to: CGPoint(x: rect.minX, y: rect.midY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)); return p
        }
    }
}

/// A strip of paper whose top and bottom were cut by a serrated blade: small, slightly uneven teeth.
struct ReceiptEdge: Shape {
    let tooth: CGFloat
    let depth: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let count = max(Int(rect.width / tooth), 1)
        let step = rect.width / CGFloat(count)
        // The same small wobble every time, so the editor and the export match.
        func wobble(_ i: Int) -> CGFloat { 0.6 + 0.4 * CGFloat((i * 37 + 11) % 7) / 6 }
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        for i in 0..<count {
            let x = rect.minX + CGFloat(i) * step
            path.addLine(to: CGPoint(x: x + step / 2, y: rect.minY + depth * wobble(i)))
            path.addLine(to: CGPoint(x: x + step, y: rect.minY))
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        for i in (0..<count).reversed() {
            let x = rect.minX + CGFloat(i) * step
            path.addLine(to: CGPoint(x: x + step / 2, y: rect.maxY - depth * wobble(i + 3)))
            path.addLine(to: CGPoint(x: x, y: rect.maxY))
        }
        path.closeSubpath()
        return path
    }
}

/// Bars of one-to-three units, the same for the same workout.
struct Barcode: Shape {
    let seed: Int

    func path(in rect: CGRect) -> Path {
        var state = UInt64(truncatingIfNeeded: seed) &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        func next(_ n: UInt64) -> Int {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int((state >> 33) % n)
        }
        let unit = rect.width / 120
        var path = Path()
        var x = rect.minX
        while x < rect.maxX - 2 * unit {
            let bar = CGFloat(1 + next(3)) * unit * 0.8
            if next(100) < 58 { path.addRect(CGRect(x: x, y: rect.minY, width: bar, height: rect.height)) }
            x += bar + CGFloat(1 + next(2)) * unit * 0.7
        }
        return path
    }
}

// MARK: Polaroid

/// An instant print of the photo with the caption, date and record written on its frame.
struct SharePolaroid: View {
    let content: ShareContent
    let u: CGFloat
    let photo: UIImage?
    let hideWeight: Bool

    var body: some View {
        VStack(spacing: 0) {
            picture.frame(width: 264 * u, height: 318 * u).clipped()
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text(content.polaroidCaption).font(PGFont.script(25 * u)).minimumScaleFactor(0.6)
                    Spacer(minLength: 8 * u)
                    Text(content.monthDay).font(PGFont.script(15 * u)).opacity(0.65).fixedSize()
                }
                Text(stats).font(.system(size: 10.5 * u, weight: .bold)).opacity(0.85).padding(.top, 8 * u)
                Text(exercises).font(.system(size: 9.5 * u, weight: .medium)).opacity(0.6).padding(.top, 2 * u)
            }
            .lineLimit(1)
            .padding(EdgeInsets(top: 12 * u, leading: 4 * u, bottom: 0, trailing: 4 * u))
            .frame(width: 264 * u, height: 104 * u, alignment: .topLeading)
        }
        .foregroundStyle(Color(hex: 0x1A1A1A))
        .padding([.top, .horizontal], 14 * u)
        .background(Color(hex: 0xFBFAF7))
        .overlay(alignment: .top) {
            Rectangle().fill(Color(hex: 0xECE2C4).opacity(0.85)).frame(width: 92 * u, height: 26 * u)
                .rotationEffect(.degrees(4)).offset(y: -12 * u)
        }
        .compositingGroup()
        .shadow(color: .black.opacity(0.5), radius: 18 * u, y: 16 * u)
    }

    @ViewBuilder
    private var picture: some View {
        if let photo {
            Image(uiImage: photo).resizable().scaledToFill()
        } else {
            ZStack {
                Color(hex: 0x2A2724)
                VStack(spacing: 8 * u) {
                    Image(systemName: "photo.badge.plus").font(.system(size: 30 * u, weight: .semibold))
                    Text("사진을 넣어 보세요").font(.system(size: 12 * u, weight: .bold))
                }
                .foregroundStyle(.white.opacity(0.45))
            }
        }
    }

    private var stats: String {
        let count = content.isSummary ? "\(content.issue)번 운동" : "\(content.issue)번째 오운완"
        return ([count] + statsParts(content, hideWeight: hideWeight).filter { !$0.hasSuffix("세트") }).joined(separator: " · ")
    }

    private var exercises: String {
        content.lines.prefix(3).map { hideWeight ? $0.name : "\($0.name) \($0.best)" }.joined(separator: " · ")
    }
}

// MARK: Record

/// 운동 시간 / 볼륨 / 세트 in big numbers, the volume in the accent color.
struct ShareRecordSummary: View {
    let content: ShareContent
    let u: CGFloat
    let style: ShareStyle

    var body: some View {
        HStack(spacing: 0) {
            if let minutes = content.minutes { cell("\(minutes)", "운동 시간(분)") } else { cell("\(content.lines.count)", "종목") }
            if style.hideWeight {
                cell("\(content.issue)", content.isSummary ? "번 운동" : "번째 오운완", color: .heat)
            } else {
                cell(kgText(content.volumeKg), "볼륨 \(unitMark)", color: .heat)
            }
            cell(content.setCount.formatted(), "세트")
        }
        .foregroundStyle(style.ink)
        .frame(width: 288 * u)
    }

    private func cell(_ value: String, _ label: String, color: Color? = nil) -> some View {
        VStack(spacing: 2 * u) {
            Text(value).font(PGFont.display(25 * u)).foregroundStyle(color ?? style.ink).lineLimit(1).minimumScaleFactor(0.5)
            Text(label).font(.system(size: 9.5 * u, weight: .bold)).opacity(0.85).lineLimit(1)
        }
        .frame(width: 96 * u)
    }
}

/// Each exercise with the muscles it worked, its e1RM and level, and every set down the right side.
struct ShareRecordList: View {
    let content: ShareContent
    let u: CGFloat
    let style: ShareStyle
    private let limit = 4
    private let setLimit = 4

    var body: some View {
        VStack(alignment: .leading, spacing: 16 * u) {
            ForEach(content.lines.prefix(limit)) { row($0) }
            if content.lines.count > limit {
                Text("외 \(content.lines.count - limit)종목").font(.system(size: 11 * u, weight: .bold)).opacity(0.85)
            }
        }
        .foregroundStyle(style.ink)
        .frame(width: 320 * u, height: 290 * u, alignment: .top)
    }

    private func row(_ line: ShareContent.Line) -> some View {
        let sets = style.hideWeight ? line.reps : line.sets
        return HStack(alignment: .top) {
            HStack(alignment: .top, spacing: 8 * u) {
                MuscleFigure(levels: line.muscles, sides: MuscleFigure.mainSide(line.muscles), height: 39 * u)
                VStack(alignment: .leading, spacing: 2 * u) {
                    Text(line.name).font(.system(size: 14 * u, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
                    HStack(spacing: 5 * u) {
                        if let e1RM = line.e1RM, !style.hideWeight { Text("e1RM \(e1RM.rounded().kgText)").opacity(0.85) }
                        if let level = line.level {
                            Text(level.displayName).font(.system(size: 8.5 * u, weight: .bold)).foregroundStyle(.white)
                                .padding(.horizontal, 5 * u).frame(height: 14 * u)
                                .background(Color.heat, in: RoundedRectangle(cornerRadius: 4 * u))
                        }
                    }
                    .font(.system(size: 10 * u, weight: .medium))
                }
                .padding(.top, 1 * u)
            }
            Spacer(minLength: 8 * u)
            VStack(alignment: .trailing, spacing: 0) {
                ForEach(Array(sets.prefix(setLimit).enumerated()), id: \.offset) { _, text in
                    Text(text).frame(height: 15 * u)
                }
                if sets.count > setLimit { Text("+\(sets.count - setLimit)세트").frame(height: 15 * u).opacity(0.75) }
            }
            .font(mono(11 * u, .semibold)).lineLimit(1).fixedSize()
        }
    }
}
