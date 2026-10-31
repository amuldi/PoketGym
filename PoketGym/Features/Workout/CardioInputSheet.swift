import SwiftUI

/// Time and distance for a cardio entry (running, bike, rope): typed, or nudged with ± chips.
struct CardioInputSheet: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let exerciseName: String
    @Binding var minutes: Double
    @Binding var km: Double
    @State private var minutesText = ""
    @State private var kmText = ""
    @FocusState private var typing: Field?

    enum Field { case minutes, km }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 2) {
                Text(exerciseName).font(PGFont.title).lineLimit(1)
                Text("시간만 적어도 돼요. 거리는 있으면 적어 주세요.").font(.pg(size: 13)).muted()
            }
            field("시간", unit: "분", text: $minutesText, focus: .minutes, steps: [-5, -1, 1, 5]) { minutes = max(minutes + $0, 0); minutesText = Self.text(minutes) }
            field("거리", unit: "km", text: $kmText, focus: .km, steps: [-1, -0.5, 0.5, 1]) { km = max(km + $0, 0); kmText = Self.text(km) }
            Button { typing = nil; dismiss() } label: {
                Text("완료").font(.pg(size: 17, weight: .black)).frame(maxWidth: .infinity).frame(height: 54)
                    .foregroundStyle(theme.onAccent).background(theme.accentColor, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("cardio.done")
        }
        .padding(.horizontal, PGMetric.screenPadding).padding(.top, 24).padding(.bottom, 16)
        .foregroundStyle(theme.text)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(theme.bg.ignoresSafeArea())
        .onAppear { minutesText = Self.text(minutes); kmText = km > 0 ? Self.text(km) : "" }
        .onChange(of: minutesText) { _, t in if let v = Self.parse(t) { minutes = v } }
        .onChange(of: kmText) { _, t in km = Self.parse(t) ?? 0 }
        .presentationDetents([.height(420), .large])
        .presentationDragIndicator(.visible)
    }

    private func field(_ title: String, unit: String, text: Binding<String>, focus: Field, steps: [Double],
                       step: @escaping (Double) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(PGFont.section)
            HStack(spacing: 8) {
                TextField("0", text: text)
                    .keyboardType(.decimalPad).focused($typing, equals: focus)
                    .font(PGFont.display(28)).monospacedDigit()
                    .padding(.horizontal, 14).frame(height: 56)
                    .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityLabel("\(title), \(unit)")
                    .accessibilityIdentifier("cardio.\(unit)")
                Text(unit).font(.pg(size: 15, weight: .bold)).muted()
            }
            HStack(spacing: 8) {
                ForEach(steps, id: \.self) { value in
                    Button { step(value) } label: {
                        Text((value > 0 ? "+" : "−") + Self.text(abs(value))).font(.pg(size: 14, weight: .bold)).monospacedDigit()
                            .frame(maxWidth: .infinity).frame(height: 38)
                            .background(.primary.opacity(0.1), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(title) \(Self.text(abs(value)))\(unit) \(value > 0 ? "더하기" : "빼기")")
                }
            }
        }
    }

    static func text(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)).grouping(.never).locale(Locale(identifier: "en_US_POSIX")))
    }

    static func parse(_ text: String) -> Double? {
        Double(text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
    }
}
