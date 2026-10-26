import SwiftUI

/// A routine card that opens its actions on a horizontal swipe: right reveals 고정, left reveals 삭제.
/// Vertical drags are left to the page scroll, and tapping an open row closes it instead of opening it.
struct RoutineSwipeRow<Content: View>: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let id: UUID
    let pinned: Bool
    @Binding var openID: UUID?
    let onOpen: () -> Void
    let onPin: () -> Void
    let onDelete: () -> Void
    @ViewBuilder let content: Content

    private let actionWidth: CGFloat = 84
    @State private var offset: CGFloat = 0
    @State private var startOffset: CGFloat = 0
    @State private var horizontal: Bool?

    var body: some View {
        ZStack {
            HStack(spacing: 0) {
                action(pinned ? "고정 해제" : "고정", symbol: pinned ? "pin.slash" : "pin", tint: nil, onPin)
                Spacer(minLength: 0)
                action("삭제", symbol: "trash", tint: .red, onDelete)
            }
            Button {
                if offset != 0 { settle(0) } else { onOpen() }
            } label: {
                content.background(theme.bg, in: RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
            }
            .buttonStyle(.plain)
            .offset(x: offset)
            .simultaneousGesture(drag)
        }
        .onChange(of: openID) { if openID != id, offset != 0 { settle(0, notify: false) } }
        .accessibilityAction(named: pinned ? "고정 해제" : "고정", onPin)
        .accessibilityAction(named: "삭제", onDelete)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 14)
            .onChanged { value in
                if horizontal == nil {
                    horizontal = abs(value.translation.width) > abs(value.translation.height) * 1.4
                    startOffset = offset
                }
                guard horizontal == true else { return }
                offset = min(max(startOffset + value.translation.width, -actionWidth - 12), actionWidth + 12)
            }
            .onEnded { value in
                defer { horizontal = nil }
                guard horizontal == true else { return }
                let projected = startOffset + value.predictedEndTranslation.width * 0.4
                if projected > actionWidth / 2 { settle(actionWidth) }
                else if projected < -actionWidth / 2 { settle(-actionWidth) }
                else { settle(0) }
            }
    }

    private func settle(_ target: CGFloat, notify: Bool = true) {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.22)) { offset = target }
        if notify { openID = target == 0 ? (openID == id ? nil : openID) : id }
    }

    private func action(_ title: String, symbol: String, tint: Color?, _ run: @escaping () -> Void) -> some View {
        Button {
            settle(0)
            run()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.pg(size: 18, weight: .bold))
                Text(title).font(.pg(size: 12, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(tint.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.primary))
            .frame(width: actionWidth - 8).frame(maxHeight: .infinity)
            .background(.primary.opacity(0.1), in: RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        // Only the side being revealed is visible and tappable.
        .opacity(visible(title) ? 1 : 0)
        .allowsHitTesting(visible(title))
        // VoiceOver gets 고정 and 삭제 as actions on the row instead.
        .accessibilityHidden(true)
    }

    private func visible(_ title: String) -> Bool { title == "삭제" ? offset < 0 : offset > 0 }
}
