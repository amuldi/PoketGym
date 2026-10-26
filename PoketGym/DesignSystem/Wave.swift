import SwiftUI

// The wave set: progress fills like water. Every piece stops moving when Reduce Motion is on.

/// Progress bar as a tube of water: the filled part's front edge ripples. Drop-in for `PGBar`.
struct WaveTube: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let fraction: Double
    var onCard = false
    var height: CGFloat = 10

    var body: some View {
        let clamped = min(max(fraction, 0), 1)
        TimelineView(.animation(paused: reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            GeometryReader { proxy in
                let width = proxy.size.width * clamped
                ZStack(alignment: .leading) {
                    Capsule().fill(.primary.opacity(0.14))
                    // The fill ends in a moving ripple instead of a flat cap.
                    Rectangle().fill(onCard ? theme.cardBar : theme.bgBar)
                        .frame(width: width)
                        .overlay(alignment: .trailing) {
                            if clamped > 0 && clamped < 1 {
                                RippleEdge(phase: reduceMotion ? 0 : t * 5, height: proxy.size.height)
                                    .fill(onCard ? theme.cardBar : theme.bgBar)
                                    .frame(width: 5)
                                    .offset(x: 4)
                            }
                        }
                }
                .clipShape(Capsule())
            }
        }
        .frame(height: height)
        .animation(.spring(response: 0.6, dampingFraction: 0.75), value: clamped)
        .accessibilityElement(children: .ignore)
        .accessibilityValue("\(Int(clamped * 100))퍼센트")
    }
}

/// The wavy front edge of a `WaveTube` fill.
private struct RippleEdge: Shape {
    var phase: Double
    let height: CGFloat

    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        var y = rect.minY
        while y <= rect.maxY {
            path.addLine(to: CGPoint(x: rect.minX + (1 + sin(y / height * 2 * .pi + phase)) * rect.width / 2, y: y))
            y += 1
        }
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
