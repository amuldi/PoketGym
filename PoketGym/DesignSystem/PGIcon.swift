import SwiftUI

/// The app's own action icons: thick rounded strokes, drawn here so they match the app's type and
/// stay the same on every device. Each is drawn in a unit square and tinted by the text color.
enum PGIcon: Hashable {
    case pause, play, timer, checkAll, flag, trash, dumbbell, plus, minus

    /// Stroke icons draw outlines; solid icons are filled shapes.
    fileprivate var isSolid: Bool { self == .play || self == .pause }

    fileprivate func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y) }
        func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> Path {
            Path(roundedRect: CGRect(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y,
                                     width: rect.width * w, height: rect.height * h), cornerRadius: rect.width * r)
        }
        var path = Path()
        switch self {
        case .pause:
            path.addPath(box(0.22, 0.16, 0.2, 0.68, 0.07))
            path.addPath(box(0.58, 0.16, 0.2, 0.68, 0.07))
        case .play:
            path.move(to: p(0.28, 0.16)); path.addLine(to: p(0.28, 0.84)); path.addLine(to: p(0.84, 0.5)); path.closeSubpath()
        case .timer:
            path.addEllipse(in: CGRect(x: rect.minX + rect.width * 0.14, y: rect.minY + rect.height * 0.22,
                                       width: rect.width * 0.72, height: rect.height * 0.72))
            path.move(to: p(0.5, 0.58)); path.addLine(to: p(0.5, 0.4))
            path.move(to: p(0.5, 0.58)); path.addLine(to: p(0.64, 0.66))
            path.move(to: p(0.38, 0.08)); path.addLine(to: p(0.62, 0.08))
        case .checkAll:
            path.move(to: p(0.06, 0.55)); path.addLine(to: p(0.26, 0.75)); path.addLine(to: p(0.6, 0.3))
            path.move(to: p(0.42, 0.62)); path.addLine(to: p(0.56, 0.76)); path.addLine(to: p(0.94, 0.26))
        case .flag:
            path.move(to: p(0.22, 0.9)); path.addLine(to: p(0.22, 0.12))
            path.move(to: p(0.22, 0.14)); path.addLine(to: p(0.84, 0.14)); path.addLine(to: p(0.68, 0.36)); path.addLine(to: p(0.84, 0.58)); path.addLine(to: p(0.22, 0.58))
        case .trash:
            path.move(to: p(0.14, 0.24)); path.addLine(to: p(0.86, 0.24))
            path.move(to: p(0.38, 0.24)); path.addLine(to: p(0.38, 0.12)); path.addLine(to: p(0.62, 0.12)); path.addLine(to: p(0.62, 0.24))
            path.move(to: p(0.24, 0.24)); path.addLine(to: p(0.3, 0.88)); path.addLine(to: p(0.7, 0.88)); path.addLine(to: p(0.76, 0.24))
            path.move(to: p(0.44, 0.42)); path.addLine(to: p(0.44, 0.7))
            path.move(to: p(0.56, 0.42)); path.addLine(to: p(0.56, 0.7))
        case .dumbbell:
            path.addPath(box(0.04, 0.34, 0.12, 0.32, 0.04))
            path.addPath(box(0.18, 0.2, 0.14, 0.6, 0.05))
            path.move(to: p(0.32, 0.5)); path.addLine(to: p(0.68, 0.5))
            path.addPath(box(0.68, 0.2, 0.14, 0.6, 0.05))
            path.addPath(box(0.84, 0.34, 0.12, 0.32, 0.04))
        case .plus:
            path.move(to: p(0.5, 0.2)); path.addLine(to: p(0.5, 0.8))
            path.move(to: p(0.2, 0.5)); path.addLine(to: p(0.8, 0.5))
        case .minus:
            path.move(to: p(0.2, 0.5)); path.addLine(to: p(0.8, 0.5))
        }
        return path
    }
}

private struct PGIconShape: Shape {
    let icon: PGIcon
    func path(in rect: CGRect) -> Path { icon.path(in: rect) }
}

struct PGIconView: View {
    let icon: PGIcon
    var size: CGFloat = 18

    var body: some View {
        Group {
            if icon.isSolid {
                PGIconShape(icon: icon).fill(.primary)
                    .overlay(PGIconShape(icon: icon).stroke(.primary, style: StrokeStyle(lineWidth: size * 0.1, lineJoin: .round)))
            } else {
                PGIconShape(icon: icon)
                    .stroke(.primary, style: StrokeStyle(lineWidth: size * 0.115, lineCap: .round, lineJoin: .round))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Icon plus label, the standard action button content.
struct PGIconLabel: View {
    let title: String
    let icon: PGIcon
    var size: CGFloat = 16

    var body: some View {
        HStack(spacing: 7) {
            PGIconView(icon: icon, size: size)
            Text(title).lineLimit(1)
        }
    }
}
