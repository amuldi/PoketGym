import SwiftUI

/// One planned set's weight and reps, made for one thumb: slide the ruler (a tick every 2.5 kg),
/// tap last time's set or ±2.5, and see which plates go on the bar. Typing is still there for exact values.
struct SetInputSheet: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let title: String
    let exerciseName: String
    let isBarbell: Bool
    /// Last time's set in the same position, offered as a one-tap fill.
    let previous: WorkoutSet?
    @Binding var weight: Double
    @Binding var reps: Int

    @State private var weightText = ""
    @State private var repsText = ""
    @FocusState private var typing: Field?

    private enum Field { case weight, reps }

    static let step = 2.5

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    header
                    weightSection
                    if isBarbell { PlateLoadingView(weight: weight) }
                    repsSection
                    Button { typing = nil; dismiss() } label: {
                        Text("완료").font(.system(size: 17, weight: .black))
                            .frame(maxWidth: .infinity).frame(height: 56)
                            .foregroundStyle(theme.onAccent)
                            .background(theme.accentColor, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("setInput.done")
                }
                .padding(.horizontal, PGMetric.screenPadding)
                .padding(.top, 12).padding(.bottom, 20)
                .foregroundStyle(theme.text)
            }
            .scrollIndicators(.hidden)
            .background(theme.bg.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button { typing = nil } label: { Image(systemName: "keyboard.chevron.compact.down") }
                        .accessibilityLabel("키보드 내리기")
                        .accessibilityIdentifier("setInput.hideKeyboard")
                }
            }
        }
        .onAppear { syncText() }
        // Typing starts from an empty field (the current value stays as the placeholder), so a tap
        // never leaves the cursor in front of the old digits; leaving it empty keeps the old value.
        .onChange(of: typing) { old, new in
            if new == .weight { weightText = "" }
            if new == .reps { repsText = "" }
            if old == .weight, Self.parse(weightText) == nil { weightText = Self.format(weight) }
            if old == .reps, Int(repsText) == nil { repsText = "\(reps)" }
        }
        .onChange(of: weight) { _, _ in if Self.parse(weightText) != weight { weightText = Self.format(weight) } }
        .onChange(of: reps) { _, _ in if Int(repsText) != reps { repsText = "\(reps)" } }
        .onChange(of: weightText) { _, text in if let v = Self.parse(text), v != weight { weight = min(max(v, 0), 999) } }
        .onChange(of: repsText) { _, text in if let v = Int(text), v != reps { reps = min(max(v, 1), 999) } }
        .presentationDetents([.height(640), .large])
        .presentationDragIndicator(.visible)
    }

    private var header: some View {
        VStack(spacing: 2) {
            Text(title).font(PGFont.title)
            Text(exerciseName).font(.system(size: 13)).lineLimit(1).muted()
        }
        .frame(maxWidth: .infinity)
    }

    private var weightSection: some View {
        VStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                TextField(Self.format(weight), text: $weightText)
                    .keyboardType(.decimalPad)
                    .focused($typing, equals: .weight)
                    .multilineTextAlignment(.center)
                    .font(PGFont.display(52)).monospacedDigit()
                    .fixedSize()
                    .accessibilityLabel("무게")
                    .accessibilityIdentifier("weight.current")
                Text("kg").font(.system(size: 18, weight: .bold)).muted()
            }
            WeightRuler(value: $weight, step: Self.step)
            HStack(spacing: 8) {
                if let previous {
                    chip("지난 세트 \(Self.format(previous.weight)) × \(previous.reps)") {
                        weight = previous.weight
                        reps = previous.reps
                    }
                    .accessibilityIdentifier("setInput.previous")
                }
                chip("-2.5") { weight = max(weight - Self.step, 0) }
                    .accessibilityLabel("무게 2.5킬로 빼기")
                chip("+2.5") { weight += Self.step }
                    .accessibilityLabel("무게 2.5킬로 더하기")
            }
        }
    }

    private var repsSection: some View {
        HStack(spacing: 12) {
            Text("횟수").font(.system(size: 13, weight: .bold)).muted()
            Spacer()
            roundButton("minus") { reps = max(reps - 1, 1) }.accessibilityLabel("횟수 1 빼기")
            TextField("\(reps)", text: $repsText)
                .keyboardType(.numberPad)
                .focused($typing, equals: .reps)
                .multilineTextAlignment(.center)
                .font(PGFont.display(34)).monospacedDigit()
                .frame(width: 70)
                .accessibilityLabel("횟수")
                .accessibilityIdentifier("reps.current")
            roundButton("plus") { reps += 1 }.accessibilityLabel("횟수 1 더하기")
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
    }

    private func chip(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 13, weight: .bold)).lineLimit(1).fixedSize()
                .padding(.horizontal, 12).frame(height: 36)
                .overlay(Capsule().strokeBorder(.primary.opacity(0.6), lineWidth: 1.5))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func roundButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 17, weight: .black))
                .frame(width: 48, height: 48)
                .background(.primary.opacity(0.12), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }

    private func syncText() {
        weightText = Self.format(weight)
        repsText = "\(reps)"
    }

    static func format(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(0...2)).grouping(.never)) }

    static func parse(_ text: String) -> Double? { Double(text.replacingOccurrences(of: ",", with: ".")) }
}

/// Horizontal ruler with a fixed needle: drag to move the scale; it snaps to `step` and ticks the
/// selection haptic at every step. Long ticks and labels every 10 kg.
struct WeightRuler: View {
    @Environment(\.theme) private var theme
    @Binding var value: Double
    var step: Double = 2.5
    var range: ClosedRange<Double> = 0...500
    /// Points per step.
    private let spacing: CGFloat = 14
    @State private var dragStart: Double?

    var body: some View {
        Canvas { context, size in
            let mid = size.width / 2
            let center = value / step
            let half = Int(size.width / spacing / 2) + 2
            let base = center.rounded(.down)
            for k in -half...half {
                let index = base + Double(k)
                let tickValue = index * step
                guard range.contains(tickValue) else { continue }
                let x = mid + CGFloat(index - center) * spacing
                let major = Int(index) % Int(10 / step) == 0
                let height: CGFloat = major ? 26 : 13
                context.opacity = major ? 0.85 : 0.4
                context.fill(Path(roundedRect: CGRect(x: x - 1, y: 6, width: 2, height: height), cornerRadius: 1), with: .foreground)
                if major {
                    context.opacity = 0.7
                    context.draw(Text("\(Int(tickValue))").font(.system(size: 10, weight: .bold)), at: CGPoint(x: x, y: 44))
                }
            }
        }
        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.2),
                                     .init(color: .black, location: 0.8), .init(color: .clear, location: 1)],
                             startPoint: .leading, endPoint: .trailing))
        .overlay(alignment: .top) {
            Capsule().fill(PGBlockBar.coral).frame(width: 4, height: 38)
        }
        .frame(height: 54)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    let start = dragStart ?? value
                    dragStart = start
                    let raw = start - Double(drag.translation.width / spacing) * step
                    let snapped = (raw / step).rounded() * step
                    let clamped = min(max(snapped, range.lowerBound), range.upperBound)
                    if clamped != value { value = clamped }
                }
                .onEnded { _ in dragStart = nil }
        )
        .sensoryFeedback(.selection, trigger: value)
        .accessibilityElement()
        .accessibilityLabel("무게 눈금")
        .accessibilityValue("\(SetInputSheet.format(value))킬로")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(value + step, range.upperBound)
            case .decrement: value = max(value - step, range.lowerBound)
            @unknown default: break
            }
        }
        .accessibilityIdentifier("weight.ruler")
    }
}

/// Plates for one side of a 20 kg bar, drawn side-on in competition colors, heaviest nearest the middle.
struct PlateLoadingView: View {
    let weight: Double
    private let calculator = PlateCalculator()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("원판 (한쪽)").font(.system(size: 12, weight: .bold)).muted()
                Spacer()
                if let loading = calculator.loading(for: weight) {
                    Text(loading.perSide.isEmpty ? "빈 바 20kg" : "바 20kg + 한쪽 \(SetInputSheet.format(loading.perSide.reduce(0, +)))kg")
                        .font(.system(size: 12, weight: .bold)).monospacedDigit()
                }
            }
            if let loading = calculator.loading(for: weight) {
                HStack(alignment: .center, spacing: 3) {
                    RoundedRectangle(cornerRadius: 2).fill(.primary.opacity(0.55)).frame(width: 18, height: 10)
                    RoundedRectangle(cornerRadius: 2).fill(.primary.opacity(0.7)).frame(width: 6, height: 26)
                    ForEach(Array(loading.perSide.enumerated()), id: \.offset) { _, plate in
                        VStack(spacing: 3) {
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(Color(hex: Self.color(plate)))
                                .overlay(RoundedRectangle(cornerRadius: 3, style: .continuous).strokeBorder(.black.opacity(0.25), lineWidth: 1))
                                .frame(width: plate >= 10 ? 13 : 10, height: Self.height(plate))
                            Text(SetInputSheet.format(plate)).font(.system(size: 9, weight: .bold)).monospacedDigit().fixedSize()
                        }
                    }
                    Rectangle().fill(.primary.opacity(0.55)).frame(height: 10).frame(maxWidth: 60)
                    Spacer(minLength: 0)
                }
                .frame(height: 74)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(loading.perSide.isEmpty ? "원판 없음" : "한쪽 원판 " + loading.perSide.map { "\(SetInputSheet.format($0))킬로" }.joined(separator: ", "))
                if !loading.isExact {
                    Text("\(SetInputSheet.format(loading.shortKg))kg는 원판으로 맞출 수 없어요").font(.system(size: 11)).muted()
                }
            } else {
                Text("빈 바(20kg)보다 가벼워요").font(.system(size: 12)).muted()
            }
        }
        .padding(12)
        .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
        .accessibilityIdentifier("plates")
    }

    /// Competition plate colors.
    static func color(_ plate: Double) -> UInt32 {
        switch plate {
        case 25: 0xD8332B
        case 20: 0x2F5DA8
        case 15: 0xE8C33A
        case 10: 0x3C8C4A
        case 5: 0xF2F0EA
        case 2.5: 0x2A2A2A
        default: 0xB8BCC2
        }
    }

    static func height(_ plate: Double) -> CGFloat {
        switch plate {
        case 20...: 58
        case 15: 52
        case 10: 46
        case 5: 34
        case 2.5: 28
        default: 22
        }
    }
}
