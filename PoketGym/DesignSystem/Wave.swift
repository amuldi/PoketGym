import SwiftUI

// The wave set: progress fills like water. Every piece stops moving when Reduce Motion is on.

/// Water surface filling a rect from the bottom up to `level` (0...1). The surface is a sine wave
/// whose phase moves over time and whose baseline tilts by `tilt` (radians, from device gravity).
struct WaveShape: Shape {
    var level: Double
    var phase: Double
    var amplitude: CGFloat = 4
    var wavelength: CGFloat = 60
    var tilt: Double = 0

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(level, phase) }
        set { level = newValue.first; phase = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        let base = rect.maxY - rect.height * min(max(level, 0), 1)
        let slope = CGFloat(tan(tilt))
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        var x = rect.minX
        while x <= rect.maxX + 1 {
            let y = base + sin((x / wavelength) * 2 * .pi + phase) * amplitude + (x - rect.midX) * slope
            path.addLine(to: CGPoint(x: x, y: y))
            x += 2
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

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

/// Rings that spread out from the center once each time `trigger` changes.
struct RippleRings: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let trigger: Int
    var color: Color = .primary
    var rings = 2
    var maxScale: CGFloat = 2.4
    @State private var start: Date?

    var body: some View {
        TimelineView(.animation(paused: start == nil || reduceMotion)) { context in
            let elapsed = start.map { context.date.timeIntervalSince($0) } ?? 10
            ZStack {
                ForEach(0..<rings, id: \.self) { i in
                    let p = min(max((elapsed - Double(i) * 0.18) / 0.9, 0), 1)
                    Circle().stroke(color, lineWidth: 2)
                        .scaleEffect(1 + (maxScale - 1) * p)
                        .opacity(p > 0 && p < 1 ? (1 - p) * 0.6 : 0)
                }
            }
        }
        .allowsHitTesting(false)
        .onChange(of: trigger) { _, _ in if !reduceMotion { start = .now } }
    }
}
