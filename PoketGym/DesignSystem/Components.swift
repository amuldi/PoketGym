import SwiftUI

// MARK: - Card

/// How grouped content is drawn. `.flat` (default) drops the card boxes: sections sit straight on
/// the background, separated by hairlines. `.card` brings back the rounded cards.
enum SurfaceStyle: String, CaseIterable, Sendable {
    case flat, card

    static let storageKey = "surfaceStyle"

    var displayName: String { self == .flat ? "플랫" : "카드" }
}

private struct SurfaceStyleKey: EnvironmentKey {
    static let defaultValue = SurfaceStyle.flat
}

extension EnvironmentValues {
    var surfaceStyle: SurfaceStyle {
        get { self[SurfaceStyleKey.self] }
        set { self[SurfaceStyleKey.self] = newValue }
    }
}

private struct CardModifier: ViewModifier {
    @Environment(\.theme) private var theme
    @Environment(\.surfaceStyle) private var surface
    var padding: CGFloat

    func body(content: Content) -> some View {
        switch surface {
        case .card:
            content
                .padding(padding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(theme.cardText)
                .background(theme.cardColor, in: RoundedRectangle(cornerRadius: PGMetric.cardRadius, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: PGMetric.cardRadius, style: .continuous))
        case .flat:
            // Same content on the background: colors inside are picked against the background.
            // Sections are told apart by spacing alone, never by lines.
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(theme.text)
                .environment(\.theme, theme.onBackground)
                .contentShape(Rectangle())
        }
    }
}

extension View {
    /// Rounded card in the theme's card color; text inside switches to the readable ink.
    func pgCard(padding: CGFloat = PGMetric.cardPadding) -> some View { modifier(CardModifier(padding: padding)) }

    /// Secondary text on any background.
    func muted() -> some View { opacity(Theme.mutedOpacity) }
}

// MARK: - Screen

/// Themed full-screen container: background, large display title, scrolling content. Once the
/// title scrolls away a small title sticks to the top on the background color, so content never
/// shows through under the status bar.
/// `pinned` (a page switcher) sits under the title and, once scrolled up to the small title, stays
/// under it so the other pages are always one tap away.
struct PGScreen<Content: View, Trailing: View, Pinned: View>: View {
    @Environment(\.theme) private var theme
    let title: String?
    let trailing: Trailing
    let pinned: Pinned
    let content: Content
    @State private var titleOffset: CGFloat = 0
    @State private var pinnedOffset: CGFloat = .infinity

    init(title: String? = nil, @ViewBuilder trailing: () -> Trailing = { EmptyView() },
         @ViewBuilder pinned: () -> Pinned = { EmptyView() }, @ViewBuilder content: () -> Content) {
        self.title = title
        self.trailing = trailing()
        self.pinned = pinned()
        self.content = content()
    }

    private var hasPinned: Bool { Pinned.self != EmptyView.self }

    var body: some View {
        ZStack(alignment: .top) {
            theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: PGMetric.sectionGap) {
                    if let title {
                        HStack {
                            Text(title).font(PGFont.display(32)).accessibilityAddTraits(.isHeader)
                            Spacer()
                            trailing
                        }
                        .frame(minHeight: 44)
                        // The title sits closer to what it names than sections sit to each other.
                        .padding(.bottom, -(PGMetric.sectionGap - PGMetric.gap - 4))
                        .background {
                            GeometryReader { proxy in
                                Color.clear.preference(key: TitleOffsetKey.self, value: proxy.frame(in: .named("pgscreen")).minY)
                            }
                        }
                    }
                    if hasPinned {
                        pinned.onGeometryChange(for: CGFloat.self) { $0.frame(in: .named("pgscreen")).minY } action: { pinnedOffset = $0 }
                    }
                    content
                }
                .padding(.horizontal, PGMetric.screenPadding)
                .padding(.top, title == nil ? 0 : 4)
                .padding(.bottom, PGMetric.tabBarClearance)
                .foregroundStyle(theme.text)
            }
            .coordinateSpace(name: "pgscreen")
            .scrollIndicators(.hidden)
            .onPreferenceChange(TitleOffsetKey.self) { titleOffset = $0 }
            // The copy appears only once the inline one has reached the small title; the small title
            // shows with it, read from the switcher's position.
            let pinnedShown = hasPinned && pinnedOffset < 44
            VStack(spacing: 0) {
                if let title { compactBar(title, shown: pinnedShown) }
                if pinnedShown {
                    pinned
                        .padding(.horizontal, PGMetric.screenPadding).padding(.bottom, 8)
                        .background(theme.bg.opacity(0.96))
                        .foregroundStyle(theme.text)
                        .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.15), value: pinnedShown)
        }
    }

    /// Small sticky title; appears once the large title has scrolled up under it.
    private func compactBar(_ title: String, shown: Bool) -> some View {
        let scrolled = shown || titleOffset < -2
        let compact = shown || titleOffset < -40
        return Text(title).font(.pg(size: 16, weight: .bold)).foregroundStyle(theme.text)
            .opacity(compact ? 1 : 0)
            .frame(maxWidth: .infinity).frame(height: 44)
            .background(theme.bg.opacity(scrolled ? 0.96 : 0).ignoresSafeArea(edges: .top))
            .animation(.easeOut(duration: 0.18), value: compact)
            .animation(.easeOut(duration: 0.18), value: scrolled)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct TitleOffsetKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// Section heading: 13pt bold name, optional detail on the right and a "자세히" hint when the
/// section opens somewhere.
struct PGSectionHeader: View {
    let title: String
    var detail: String? = nil
    var more = false

    var body: some View {
        HStack(spacing: 6) {
            Text(title).font(PGFont.section).lineLimit(1)
            Spacer(minLength: 8)
            if let detail { Text(detail).font(.pg(size: 12, weight: .bold)).monospacedDigit().lineLimit(1).muted() }
            if more {
                HStack(spacing: 2) {
                    Text("자세히")
                    Image(systemName: "chevron.right").font(.pg(size: 10, weight: .bold))
                }
                .font(.pg(size: 12, weight: .semibold)).opacity(0.6)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// 40pt round icon button content. Only the main action of a screen is filled; the rest use the card color.
struct PGIconButtonLabel: View {
    @Environment(\.theme) private var theme
    let systemName: String
    var filled = false

    var body: some View {
        Image(systemName: systemName).font(.pg(size: 16, weight: .bold))
            .frame(width: 40, height: 40)
            .foregroundStyle(filled ? theme.onActionFill : (theme.card == theme.background ? theme.text : theme.cardText))
            .background(filled ? AnyShapeStyle(theme.actionFill)
                               : (theme.card == theme.background ? AnyShapeStyle(theme.text.opacity(0.1)) : AnyShapeStyle(theme.cardColor)),
                        in: Circle())
            .contentShape(Circle())
    }
}

// MARK: - Text pieces

/// Big number with a small unit, in the display face.
struct PGNumber: View {
    let value: String
    var unit: String?
    var size: CGFloat = 28

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(value).font(PGFont.display(size)).monospacedDigit()
            if let unit {
                Text(unit).font(.system(size: size * 0.42, weight: .bold)).opacity(Theme.mutedOpacity)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .accessibilityElement(children: .combine)
    }
}

/// Short facts separated by spacing, never by punctuation: "5종목  15세트  55분".
struct MetaLine: View {
    let items: [String]

    init(_ items: [String]) { self.items = items }

    var body: some View {
        HStack(spacing: 10) {
            ForEach(items, id: \.self) { Text($0) }
        }
        .font(.pg(size: 12))
        .opacity(Theme.mutedOpacity)
        .lineLimit(1)
    }
}

/// The main body parts of an exercise or routine as small chips ("가슴", "삼두"). Lists use these
/// instead of body figures; figures stay on the analysis body and the workout result.
struct MuscleChips: View {
    let muscles: [Muscle]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(muscles, id: \.self) { muscle in
                Text(muscle.displayName).font(.pg(size: 11, weight: .bold))
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(.primary.opacity(0.1), in: Capsule())
            }
        }
        .lineLimit(1)
        .fixedSize()
    }
}

extension Exercise {
    /// The muscles it works hardest, strongest first.
    func mainMuscles(_ limit: Int = 2) -> [Muscle] {
        Array(contributions.sorted { $0.weight > $1.weight }.map(\.muscle).prefix(limit))
    }
}

extension Dictionary where Key == Muscle, Value == MuscleIntensity {
    /// The most worked muscles, for chips.
    func mainMuscles(_ limit: Int = 2) -> [Muscle] {
        Array(filter { $0.value != .none }.sorted { ($0.value, $1.key.rawValue) > ($1.value, $0.key.rawValue) }.map(\.key).prefix(limit))
    }
}

// MARK: - Buttons

enum PGButtonStyleKind { case primary, secondary }

struct PGButtonStyle: ButtonStyle {
    @Environment(\.theme) private var theme
    var kind: PGButtonStyleKind = .primary
    var height: CGFloat = 46

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.pg(size: 15, weight: .bold))
            .lineLimit(1).minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, minHeight: height)
            .foregroundStyle(kind == .primary ? theme.onAccent : theme.cardText)
            .background(kind == .primary ? theme.accentColor : theme.cardColor, in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Small accent pill ("시작", "적용").
struct PGPill: View {
    @Environment(\.theme) private var theme
    let title: String

    var body: some View {
        Text(title)
            .font(.pg(size: 12, weight: .bold))
            .lineLimit(1).fixedSize()
            .padding(.horizontal, 12).padding(.vertical, 6)
            .foregroundStyle(theme.onAccent)
            .background(theme.accentColor, in: Capsule())
    }
}

// MARK: - Progress

struct PGBar: View {
    @Environment(\.theme) private var theme
    let fraction: Double
    /// True inside a card: the fill color is picked against the card, not the background.
    var onCard = false

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(.primary.opacity(0.16))
                Capsule().fill(onCard ? theme.cardBar : theme.bgBar)
                    .frame(width: proxy.size.width * min(max(fraction, 0), 1))
            }
        }
        .frame(height: 6)
        .accessibilityElement(children: .ignore)
        .accessibilityValue("\(Int(min(max(fraction, 0), 1) * 100))퍼센트")
    }
}

// MARK: - Lists

/// Two-line tappable row used on cards: title, optional detail, chevron.
struct PGChevron: View {
    var body: some View {
        Image(systemName: "chevron.right").font(.pg(size: 13, weight: .bold)).opacity(0.5)
    }
}

/// Row with a label on the left and any trailing content, with a hairline above all but the first.
struct PGRow<Trailing: View>: View {
    let title: String
    let trailing: Trailing

    init(_ title: String, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.trailing = trailing()
    }

    var body: some View {
        HStack {
            Text(title).font(.pg(size: 14)).lineLimit(1)
            Spacer(minLength: 8)
            trailing.lineLimit(1)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}

// MARK: - Segment

/// Pill-shaped switcher. Uses text only; the selected segment fills with the accent.
struct PGSegment<Value: Hashable>: View {
    @Environment(\.theme) private var theme
    let options: [(value: Value, title: String)]
    @Binding var selection: Value
    var onCard = false

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.value) { option in
                Button { withAnimation(.snappy) { selection = option.value } } label: {
                    Text(option.title).font(.pg(size: 13, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .foregroundStyle(selection == option.value ? (onCard ? theme.onAccent : theme.onAccent) : .primary.opacity(0.6))
                        .background { if selection == option.value { Capsule().fill(theme.accentColor) } }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == option.value ? .isSelected : [])
            }
        }
        .padding(3)
        .background(.primary.opacity(0.1), in: Capsule())
    }
}

/// Small two- or three-way switch for a setting inside a card (a period, a unit), shaped unlike the
/// full-width page switcher so the two never read as the same control.
struct PGMiniSegment<Value: Hashable>: View {
    @Environment(\.theme) private var theme
    let options: [(value: Value, title: String)]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.value) { option in
                Button { withAnimation(.snappy) { selection = option.value } } label: {
                    Text(option.title).font(.pg(size: 11, weight: .bold)).lineLimit(1)
                        .padding(.horizontal, 10).frame(minHeight: 26)
                        .foregroundStyle(selection == option.value ? theme.onAccent : .primary.opacity(0.6))
                        .background { if selection == option.value { Capsule().fill(theme.accentColor) } }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == option.value ? .isSelected : [])
            }
        }
        .padding(2)
        .background(.primary.opacity(0.1), in: Capsule())
    }
}

/// What appears in a place that has nothing yet: a faint picture of what will be there, one line on
/// how it fills, and at most one button for the easiest next step.
struct PGEmptyCard<Art: View>: View {
    let message: String
    var action: (title: String, run: () -> Void)? = nil
    @ViewBuilder let art: Art

    var body: some View {
        VStack(spacing: 12) {
            art.frame(maxWidth: .infinity).allowsHitTesting(false).accessibilityHidden(true)
            Text(message).font(.pg(size: 14, weight: .bold)).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let action {
                Button(action.title, action: action.run).buttonStyle(PGButtonStyle())
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .overlay(RoundedRectangle(cornerRadius: PGMetric.cardRadius, style: .continuous)
            .strokeBorder(.primary.opacity(0.2), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
    }
}

/// Gauge drawn as ten blocks, for values that describe a state (recovery, balance) rather than an
/// amount, so the level reads at a glance by counting blocks.
struct PGBlockBar: View {
    @Environment(\.theme) private var theme
    let fraction: Double
    /// Fill color; nil uses the progress color, or coral when the value is low (under 40%).
    var color: Color? = nil
    var blocks = 10
    var onCard = true

    static let coral = Color(hex: 0xEB5D56)

    var body: some View {
        let lit = Int((min(max(fraction, 0), 1) * Double(blocks)).rounded())
        let fill = color ?? (fraction < 0.4 ? Self.coral : (onCard ? theme.cardBar : theme.bgBar))
        HStack(spacing: 2) {
            ForEach(0..<blocks, id: \.self) { i in
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(i < lit ? AnyShapeStyle(fill) : AnyShapeStyle(.primary.opacity(0.16)))
            }
        }
        .frame(height: 12)
        .accessibilityElement(children: .ignore)
        .accessibilityValue("\(Int((min(max(fraction, 0), 1) * 100).rounded()))퍼센트")
    }
}

/// Muscle-load style bar: label left, value right, bar underneath.
struct PGMeter: View {
    let title: String
    let value: String
    let fraction: Double
    var opacity: Double = 1

    var body: some View {
        VStack(spacing: 5) {
            HStack {
                Text(title).font(.pg(size: 12, weight: .bold)).lineLimit(1)
                Spacer(minLength: 6)
                Text(value).font(.pg(size: 12, weight: .bold)).monospacedDigit().lineLimit(1).fixedSize().muted()
            }
            PGBar(fraction: fraction, onCard: true).opacity(opacity)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Flow layout

/// Lays children out left to right and wraps to a new line when the row is full.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: proposal.width ?? .infinity, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, origin) in zip(subviews, arrange(width: bounds.width, subviews: subviews).origins) {
            subview.place(at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y), proposal: .unspecified)
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> (size: CGSize, origins: [CGPoint]) {
        var origins: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { x = 0; y += rowHeight + spacing; rowHeight = 0 }
            origins.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            maxX = max(maxX, x - spacing)
        }
        return (CGSize(width: maxX, height: y + rowHeight), origins)
    }
}
