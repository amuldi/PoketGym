import CoreMotion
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

/// The logo silhouette filled with water up to `progress`; the surface sways and tilts with the phone.
struct LiquidSilhouette: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let progress: Double
    var onCard = false
    @State private var tilt = MotionTilt()

    var body: some View {
        let shape = Image("Brand/silhouette").resizable().scaledToFit()
        shape.hidden()
            .overlay {
                TimelineView(.animation(paused: reduceMotion)) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    ZStack {
                        Rectangle().fill(.primary.opacity(0.16))
                        WaveShape(level: progress, phase: reduceMotion ? 0 : t * 2.4, amplitude: 2.5, wavelength: 26,
                                  tilt: reduceMotion ? 0 : tilt.angle * 0.6)
                            .fill((onCard ? theme.cardBar : theme.bgBar).opacity(0.55))
                        WaveShape(level: progress, phase: reduceMotion ? 0 : t * 3.1 + 1.6, amplitude: 2, wavelength: 20,
                                  tilt: reduceMotion ? 0 : tilt.angle * 0.6)
                            .fill(onCard ? theme.cardBar : theme.bgBar)
                    }
                }
                .mask { shape }
            }
            .animation(.spring(response: 0.9, dampingFraction: 0.8), value: progress)
            .onAppear { if !reduceMotion { tilt.start() } }
            .onDisappear { tilt.stop() }
            .accessibilityElement(children: .ignore)
            .accessibilityValue("\(Int(min(max(progress, 0), 1) * 100))퍼센트")
    }
}

/// Device roll from gravity, smoothed, for tilting water surfaces. Stays 0 where there is no motion data.
@Observable
final class MotionTilt {
    var angle: Double = 0
    @ObservationIgnored private let manager = CMMotionManager()

    func start() {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 30
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let g = motion?.gravity else { return }
            let target = max(min(atan2(g.x, -g.y), 0.5), -0.5)
            self.angle += (target - self.angle) * 0.15
        }
    }

    func stop() { manager.stopDeviceMotionUpdates() }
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
