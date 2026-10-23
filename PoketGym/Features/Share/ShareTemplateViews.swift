import SwiftUI

// Pieces used by the card templates. Every size is a fraction of the card width `w`, so the editor
// preview, the template thumbnails and the exported 1080x1920 image all look the same.

private let ko = Locale(identifier: "ko_KR")

/// A kg total as a whole number in the user's unit; the card prints the unit next to it.
private func kgText(_ kg: Double) -> String { WeightUnit.current.display(kg).formatted(.number.precision(.fractionLength(0))) }
private var unitMark: String { WeightUnit.current.symbol }

/// Small letter-spaced label, the editorial touch used across the templates.
struct ShareLabel: View {
    let text: String
    let w: CGFloat
    var body: some View {
        Text(text).font(.system(size: w * 0.026, weight: .heavy)).tracking(w * 0.004).lineLimit(1).opacity(0.75)
    }
}

/// Three numbers side by side with hairline dividers (Strava-style footer).
struct ShareStatsStrip: View {
    let content: ShareContent
    let w: CGFloat
    let ink: Color

    var body: some View {
        VStack(spacing: w * 0.03) {
            Rectangle().fill(ink.opacity(0.5)).frame(height: 1)
            HStack(spacing: 0) {
                cell("총 무게", kgText(content.volumeKg), unitMark)
                divider
                if let minutes = content.minutes {
                    cell("시간", "\(minutes)", "분")
                } else if content.isSummary {
                    cell("운동", "\(content.issue)", "회")
                } else {
                    cell("종목", "\(content.exerciseCount)", nil)
                }
                divider
                cell("세트", content.setCount.formatted(), nil)
            }
        }
        .foregroundStyle(ink)
        .frame(width: w * 0.86)
    }

    private var divider: some View { Rectangle().fill(ink.opacity(0.35)).frame(width: 1, height: w * 0.11) }

    private func cell(_ title: String, _ value: String, _ unit: String?) -> some View {
        VStack(spacing: w * 0.008) {
            ShareLabel(text: title, w: w)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value).font(PGFont.display(w * 0.075)).lineLimit(1).minimumScaleFactor(0.5)
                if let unit { Text(unit).font(.system(size: w * 0.032, weight: .bold)) }
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// The total as one huge number that fills the width.
struct ShareBigNumber: View {
    let content: ShareContent
    let w: CGFloat
    let ink: Color

    var body: some View {
        VStack(spacing: 0) {
            ShareLabel(text: content.dateText, w: w)
            Text(kgText(content.volumeKg)).font(PGFont.display(w * 0.3)).lineLimit(1).minimumScaleFactor(0.2)
                .frame(width: w * 0.92)
            HStack {
                Text(content.volumeLabel).font(.system(size: w * 0.04, weight: .heavy))
                Spacer()
                Text(unitMark.uppercased()).font(PGFont.display(w * 0.06))
            }
            .frame(width: w * 0.86)
        }
        .foregroundStyle(ink)
    }
}

/// A till receipt: brand, date, one line per exercise, totals and a barcode, on torn paper.
struct ShareReceipt: View {
    let content: ShareContent
    let w: CGFloat
    private let paperInk = Color(white: 0.08)

    var body: some View {
        VStack(spacing: w * 0.016) {
            Text(AppInfo.displayName).font(PGFont.script(w * 0.075))
            Text("WORKOUT RECEIPT").font(.system(size: w * 0.026, weight: .bold, design: .monospaced)).tracking(w * 0.006)
            Text(content.dateText).font(.system(size: w * 0.026, design: .monospaced))
            dashes
            ForEach(content.lines.prefix(6)) { line in
                VStack(alignment: .leading, spacing: 1) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(line.name).lineLimit(1)
                        Spacer(minLength: w * 0.02)
                        Text("\(kgText(line.kg))\(unitMark)").lineLimit(1).fixedSize()
                    }
                    .font(.system(size: w * 0.03, weight: .semibold, design: .monospaced))
                    Text(line.sets.isEmpty ? line.detail : line.sets).font(.system(size: w * 0.024, design: .monospaced)).opacity(0.6).lineLimit(1)
                }
            }
            if content.lines.count > 6 {
                Text("외 \(content.lines.count - 6)종목").font(.system(size: w * 0.024, design: .monospaced)).opacity(0.6)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            dashes
            row("SETS", content.setCount.formatted())
            if let minutes = content.minutes { row("TIME", "\(minutes)분") }
            if content.isSummary { row("WORKOUTS", "\(content.issue)회") } else { row("EXERCISES", "\(content.exerciseCount)") }
            HStack(alignment: .firstTextBaseline) {
                Text("TOTAL").font(.system(size: w * 0.042, weight: .black, design: .monospaced))
                Spacer()
                Text("\(kgText(content.volumeKg))\(unitMark)").font(.system(size: w * 0.05, weight: .black, design: .monospaced)).lineLimit(1).minimumScaleFactor(0.6)
            }
            dashes
            ShareBarcode(seed: Int(content.volumeKg) &+ content.issue).frame(height: w * 0.07)
            Text("THANK YOU FOR LIFTING").font(.system(size: w * 0.022, weight: .bold, design: .monospaced)).tracking(w * 0.004)
        }
        .foregroundStyle(paperInk)
        .padding(.horizontal, w * 0.055).padding(.vertical, w * 0.06)
        .frame(width: w * 0.76)
        .background(ReceiptPaper(tooth: w * 0.018).fill(Color(red: 0.98, green: 0.975, blue: 0.96)))
        .shadow(color: .black.opacity(0.3), radius: w * 0.02, y: w * 0.01)
    }

    private var dashes: some View {
        Line().stroke(paperInk.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [w * 0.012, w * 0.008])).frame(height: 1)
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
        }
        .font(.system(size: w * 0.028, weight: .semibold, design: .monospaced))
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var p = Path(); p.move(to: CGPoint(x: rect.minX, y: rect.midY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)); return p
        }
    }
}

/// Paper with a zigzag torn edge top and bottom.
struct ReceiptPaper: Shape {
    let tooth: CGFloat

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let count = max(Int(rect.width / (tooth * 2)), 1)
        let step = rect.width / CGFloat(count)
        p.move(to: CGPoint(x: rect.minX, y: rect.minY + tooth))
        for i in 0..<count {
            let x = rect.minX + CGFloat(i) * step
            p.addLine(to: CGPoint(x: x + step / 2, y: rect.minY))
            p.addLine(to: CGPoint(x: x + step, y: rect.minY + tooth))
        }
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - tooth))
        for i in 0..<count {
            let x = rect.maxX - CGFloat(i) * step
            p.addLine(to: CGPoint(x: x - step / 2, y: rect.maxY))
            p.addLine(to: CGPoint(x: x - step, y: rect.maxY - tooth))
        }
        p.closeSubpath()
        return p
    }
}

/// Decorative barcode; the bar pattern comes from the workout so it is stable for one card.
struct ShareBarcode: View {
    let seed: Int

    var body: some View {
        GeometryReader { proxy in
            let widths = Self.pattern(seed: seed)
            let total = widths.reduce(0, +)
            HStack(spacing: 0) {
                ForEach(Array(widths.enumerated()), id: \.offset) { index, units in
                    Rectangle().fill(index.isMultiple(of: 2) ? Color.black.opacity(0.85) : .clear)
                        .frame(width: proxy.size.width * units / total)
                }
            }
        }
    }

    static func pattern(seed: Int) -> [CGFloat] {
        var state = UInt64(truncatingIfNeeded: seed) &* 2862933555777941757 &+ 3037000493
        return (0..<46).map { _ in
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat(1 + (state >> 33) % 3)
        }
    }
}

/// Magazine masthead: the app name as a cover title, with an issue line under a rule.
struct ShareMasthead: View {
    let content: ShareContent
    let w: CGFloat
    let ink: Color

    var body: some View {
        VStack(spacing: w * 0.012) {
            Text("POKÉTGYM").font(PGFont.display(w * 0.19)).lineLimit(1).minimumScaleFactor(0.3).frame(width: w * 0.92)
            Rectangle().fill(ink).frame(width: w * 0.9, height: 2)
            HStack {
                Text("VOL \(content.issue)")
                Spacer()
                Text(content.dateText)
            }
            .font(.system(size: w * 0.028, weight: .heavy)).tracking(w * 0.003).lineLimit(1)
            .frame(width: w * 0.9)
        }
        .foregroundStyle(ink)
    }
}

/// Cover lines down the left: the total as the headline, then the workout in short lines.
struct ShareCoverLines: View {
    let content: ShareContent
    let w: CGFloat
    let ink: Color

    var body: some View {
        VStack(alignment: .leading, spacing: w * 0.012) {
            ShareLabel(text: content.headline, w: w)
            HStack(alignment: .firstTextBaseline, spacing: w * 0.01) {
                Text(kgText(content.volumeKg)).font(PGFont.display(w * 0.11)).lineLimit(1).minimumScaleFactor(0.5)
                Text(unitMark.uppercased()).font(PGFont.display(w * 0.045))
            }
            Rectangle().fill(ink).frame(width: w * 0.12, height: 3)
            ForEach(content.lines.prefix(3)) { line in
                Text(line.name).font(.system(size: w * 0.036, weight: .heavy)).lineLimit(1)
            }
            Text("\(content.setCount)세트  \(content.exerciseCount)종목" + (content.minutes.map { "  \($0)분" } ?? "")).font(.system(size: w * 0.03, weight: .semibold)).opacity(0.8)
        }
        .frame(width: w * 0.56, alignment: .leading)
        .foregroundStyle(ink)
    }
}

/// Instant photo: the picture inside a white frame with a handwritten line underneath.
struct SharePolaroid: View {
    let content: ShareContent
    let photo: UIImage?
    let w: CGFloat

    var body: some View {
        VStack(spacing: w * 0.03) {
            ZStack {
                if let photo {
                    Image(uiImage: photo).resizable().scaledToFill()
                } else {
                    Color(white: 0.12)
                    Image("Brand/silhouette").renderingMode(.template).resizable().scaledToFit()
                        .foregroundStyle(.white.opacity(0.12)).padding(w * 0.08)
                }
            }
            .frame(width: w * 0.66, height: w * 0.8)
            .clipped()
            VStack(spacing: w * 0.004) {
                Text("\(kgText(content.volumeKg))\(unitMark) 들었다").font(PGFont.script(w * 0.062)).lineLimit(1).minimumScaleFactor(0.5)
                Text(content.dateText).font(PGFont.script(w * 0.036)).opacity(0.7).lineLimit(1)
            }
            .foregroundStyle(Color(white: 0.1))
        }
        .padding([.top, .horizontal], w * 0.04).padding(.bottom, w * 0.06)
        .background(Color(red: 0.98, green: 0.975, blue: 0.96))
        .shadow(color: .black.opacity(0.35), radius: w * 0.025, y: w * 0.012)
    }
}

/// Title block top-left: the small headline over the date, like a story caption.
struct ShareHeading: View {
    let content: ShareContent
    let w: CGFloat
    let ink: Color

    var body: some View {
        VStack(alignment: .leading, spacing: w * 0.008) {
            ShareLabel(text: content.headline, w: w)
            Text(content.dateText).font(.system(size: w * 0.058, weight: .black)).lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(width: w * 0.86, alignment: .leading)
        .foregroundStyle(ink)
    }
}

/// Classic card top: headline and date, the total in big type, then time, sets and exercises on one line.
struct ShareClassicHeader: View {
    let content: ShareContent
    let w: CGFloat
    let ink: Color

    var body: some View {
        VStack(alignment: .leading, spacing: w * 0.01) {
            HStack(spacing: w * 0.02) {
                Capsule().fill(ink).frame(width: w * 0.05, height: w * 0.008)
                Text(content.headline).font(.system(size: w * 0.03, weight: .heavy)).tracking(w * 0.003)
                Text(content.dateText).font(.system(size: w * 0.03, weight: .semibold)).opacity(0.75)
            }
            .lineLimit(1)
            HStack(alignment: .firstTextBaseline, spacing: w * 0.015) {
                Text(kgText(content.volumeKg)).font(PGFont.display(w * 0.2)).lineLimit(1).minimumScaleFactor(0.4)
                Text(unitMark.uppercased()).font(PGFont.display(w * 0.06))
            }
            HStack(spacing: w * 0.05) {
                if let minutes = content.minutes { stat("\(minutes)", "분") }
                stat(content.setCount.formatted(), "세트")
                stat("\(content.exerciseCount)", "종목")
                if content.isSummary { stat("\(content.issue)", "번 운동") }
            }
        }
        .frame(width: w * 0.86, alignment: .leading)
        .foregroundStyle(ink)
    }

    private func stat(_ value: String, _ unit: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(value).font(PGFont.display(w * 0.055))
            Text(unit).font(.system(size: w * 0.03, weight: .bold)).opacity(0.8)
        }
        .lineLimit(1)
    }
}

/// Every exercise with all of its sets, the part people actually want to show off.
struct ShareWorkoutLog: View {
    let content: ShareContent
    let w: CGFloat
    let ink: Color
    /// Four rows keep the list clear of the logo at the bottom of the card.
    private let limit = 4

    var body: some View {
        VStack(alignment: .leading, spacing: w * 0.022) {
            HStack {
                Text(content.linesTitle).font(.system(size: w * 0.028, weight: .heavy)).tracking(w * 0.003)
                Spacer()
                Text("\(content.lines.count)종목").font(.system(size: w * 0.028, weight: .bold)).opacity(0.7)
            }
            .lineLimit(1)
            Rectangle().fill(ink.opacity(0.45)).frame(height: 1)
            ForEach(Array(content.lines.prefix(limit).enumerated()), id: \.element.id) { index, line in
                HStack(alignment: .firstTextBaseline, spacing: w * 0.03) {
                    Text(String(format: "%02d", index + 1)).font(.system(size: w * 0.028, weight: .bold)).monospacedDigit().opacity(0.55)
                    VStack(alignment: .leading, spacing: w * 0.004) {
                        Text(line.name).font(.system(size: w * 0.04, weight: .heavy)).lineLimit(1)
                        Text(line.sets.isEmpty ? line.detail : line.sets).font(.system(size: w * 0.031, weight: .medium)).monospacedDigit()
                            .lineLimit(1).minimumScaleFactor(0.6).opacity(0.85)
                    }
                    Spacer(minLength: 0)
                }
            }
            if content.lines.count > limit {
                Text("외 \(content.lines.count - limit)종목").font(.system(size: w * 0.028, weight: .bold)).opacity(0.7)
            }
        }
        .frame(width: w * 0.86, alignment: .leading)
        .foregroundStyle(ink)
    }
}
