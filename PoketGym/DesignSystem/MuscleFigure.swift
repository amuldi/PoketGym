import SwiftUI

/// Front and/or back body model. Worked muscles are tinted with one color; the amount of
/// intensity is only opacity, and the edges are soft so the muscle texture underneath stays visible.
struct MuscleFigure: View {
    enum Side: String, CaseIterable { case front, back }

    @Environment(\.theme) private var theme

    let levels: [Muscle: MuscleIntensity]
    var sides: [Side] = [.front, .back]
    /// Height of one body in points; width follows the 2:3 image ratio.
    var height: CGFloat = 120
    /// Per-muscle hue for maps that show a state rather than intensity (the recovery map).
    /// Muscles not listed keep the one heat color.
    var colors: [Muscle: Color] = [:]

    static let frontMuscles: [Muscle] = [.chest, .shoulder, .biceps, .abs, .quadriceps, .calf]
    static let backMuscles: [Muscle] = [.back, .shoulder, .triceps, .glute, .hamstring, .calf]

    /// Front, back or both, depending on where the given muscles are drawn. Shared muscles
    /// (shoulder, calf) count for whichever side the other muscles need.
    static func sides(showing muscles: [Muscle]) -> [Side] {
        let set = Set(muscles)
        let front = set.subtracting(backMuscles).isEmpty == false
        let back = set.subtracting(frontMuscles).isEmpty == false
        switch (front, back) {
        case (true, false): return [.front]
        case (false, true): return [.back]
        default: return [.front, .back]
        }
    }

    /// Opacity of the tint per intensity.
    static func opacity(_ level: MuscleIntensity) -> Double {
        switch level {
        case .none: 0
        case .low: 0.38
        case .moderate: 0.62
        case .high: 0.9
        }
    }

    var body: some View {
        HStack(spacing: height * 0.02) {
            ForEach(sides, id: \.self) { body(for: $0) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
    }

    private func body(for side: Side) -> some View {
        let muscles = side == .front ? Self.frontMuscles : Self.backMuscles
        let blur = height < 80 ? 0.6 : height * 0.007
        let silhouette = Image("Body/body_\(side.rawValue)").resizable().scaledToFit()
        return ZStack {
            silhouette
            // The tint is built flat, clipped to the body outline (no glow past the edges), then
            // multiplied onto the body so the muscle shading stays visible through it.
            tint(muscles, side: side, blur: blur).mask { silhouette }.blendMode(.multiply)
            tint(muscles, side: side, blur: blur).mask { silhouette }.opacity(0.35).blendMode(.color)
        }
        .compositingGroup()
        .frame(width: height * 2 / 3, height: height)
    }

    private func tint(_ muscles: [Muscle], side: Side, blur: CGFloat) -> some View {
        ZStack {
            ForEach(muscles, id: \.self) { muscle in
                if let level = levels[muscle], level != .none {
                    Image("Body/mask_\(side.rawValue)_\(muscle.rawValue)").resizable().renderingMode(.template).scaledToFit()
                        .foregroundStyle(colors[muscle] ?? Color(hex: 0xFF4A2E))
                        .opacity(Self.opacity(level))
                        .blur(radius: blur)
                }
            }
        }
    }

    private var accessibilitySummary: String {
        let worked = levels.filter { $0.value != .none }.sorted { $0.value > $1.value }
        guard !worked.isEmpty else { return "운동한 부위 없음" }
        return worked.map { "\($0.key.displayName) \($0.value.displayName)" }.joined(separator: ", ")
    }
}

extension Exercise {
    /// The side(s) of the body that show this exercise's muscles: a triceps pushdown is seen from the back.
    var figureSides: [MuscleFigure.Side] {
        MuscleFigure.sides(showing: contributions.map(\.muscle))
    }

    /// Muscles this exercise works as intensities, for thumbnails: strongest contribution is high.
    var thumbnailLevels: [Muscle: MuscleIntensity] {
        let top = contributions.map(\.weight).max() ?? 0
        guard top > 0 else { return [:] }
        return Dictionary(contributions.map { c in
            let ratio = c.weight / top
            return (c.muscle, ratio > 2.0 / 3 ? MuscleIntensity.high : ratio > 1.0 / 3 ? .moderate : .low)
        }, uniquingKeysWith: { max($0, $1) })
    }
}

/// Logo silhouette that fills from the bottom as `progress` goes from 0 to 1.
struct SilhouetteFill: View {
    @Environment(\.theme) private var theme
    let progress: Double
    var onCard = false

    var body: some View {
        let shape = Image("Brand/silhouette").resizable().scaledToFit()
        shape.foregroundStyle(.primary.opacity(0.18))
            .hidden()
            .overlay {
                GeometryReader { proxy in
                    ZStack(alignment: .bottom) {
                        Rectangle().fill(.primary.opacity(0.18))
                        Rectangle().fill(onCard ? theme.cardBar : theme.bgBar)
                            .frame(height: proxy.size.height * min(max(progress, 0), 1))
                    }
                }
                .mask { shape }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityValue("\(Int(min(max(progress, 0), 1) * 100))퍼센트")
    }
}
