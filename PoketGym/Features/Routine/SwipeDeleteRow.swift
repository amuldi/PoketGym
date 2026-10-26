import SwiftUI

/// A row that reveals a red trash button when swiped to the left; tapping the button deletes.
/// Vertical drags are left to the page scroll. Swipe right (or tap the button) to close it.
struct SwipeDeleteRow<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// True while something else (a reorder drag) owns the touch.
    let suspended: Bool
    let onDelete: () -> Void
    @ViewBuilder let content: Content

    private let actionWidth: CGFloat = 76
    @State private var offset: CGFloat = 0
    @State private var startOffset: CGFloat = 0
    @State private var horizontal: Bool?

    var body: some View {
        ZStack(alignment: .trailing) {
            Button {
                settle(0)
                onDelete()
            } label: {
                Image(systemName: "trash").font(.pg(size: 20, weight: .bold)).foregroundStyle(.red)
                    .frame(width: actionWidth - 8).frame(maxHeight: .infinity)
                    .background(.primary.opacity(0.1), in: RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .opacity(offset < 0 ? 1 : 0)
            .allowsHitTesting(offset < 0)
            .accessibilityHidden(true)
            content
                .offset(x: offset)
                .simultaneousGesture(drag)
                .accessibilityAction(named: "삭제", onDelete)
        }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 14)
            .onChanged { value in
                guard !suspended else { return }
                if horizontal == nil {
                    horizontal = abs(value.translation.width) > abs(value.translation.height) * 1.4
                    startOffset = offset
                }
                guard horizontal == true else { return }
                offset = min(max(startOffset + value.translation.width, -actionWidth - 12), 0)
            }
            .onEnded { value in
                defer { horizontal = nil }
                guard horizontal == true else { return }
                let projected = startOffset + value.predictedEndTranslation.width * 0.4
                settle(projected < -actionWidth / 2 ? -actionWidth : 0)
            }
    }

    private func settle(_ target: CGFloat) {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.22)) { offset = target }
    }
}
