import SwiftUI

/// List row showing a muscle's Estimated Muscle Load with a simple relative bar.
/// Used by Home (top muscles) and Insights (full list).
struct EstimatedLoadRow: View {
    let item: RankedMuscleLoad

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            LabeledContent(item.muscle.displayName,
                           value: item.value.formatted(.number.precision(.fractionLength(0))))
            RelativeBar(fraction: item.fraction)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.muscle.displayName)
        .accessibilityValue("추정 부하 \(item.value.formatted(.number.precision(.fractionLength(0))))")
    }
}

private struct RelativeBar: View {
    let fraction: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule().fill(.tint)
                    .frame(width: proxy.size.width * min(max(fraction, 0), 1))
            }
        }
        .frame(height: 6)
    }
}

#Preview {
    List {
        ForEach(RankedMuscleLoad.ranked([.chest: 1000, .triceps: 500, .shoulder: 400])) {
            EstimatedLoadRow(item: $0)
        }
    }
}
