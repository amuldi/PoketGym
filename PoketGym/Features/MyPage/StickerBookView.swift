import SwiftUI

/// Sticker book, picture first: kind chips on top, that kind's collections in a strip, then every
/// sticker in two staggered columns. Ones not collected yet show as silhouettes with their weight.
struct StickerBookView: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    @State private var sort: Sort = .nearly
    @State private var kind: Sticker.Category?
    @State private var selected: Sticker?

    enum Sort: Hashable { case nearly, owned, book }

    /// Kinds that have stickers, in book order (animals and dinosaurs first).
    private var kinds: [Sticker.Category] {
        let present = Set(store.stickerBook.stickers.map(\.category))
        return Sticker.Category.allCases.filter(present.contains).enumerated()
            .sorted { ($0.element.bookRank, $0.offset) < ($1.element.bookRank, $1.offset) }.map(\.element)
    }

    private func collections(_ owned: Set<String>) -> [StickerCollection] {
        let shown = StickerCollections.all.filter { kind == nil || Self.kind(of: $0) == kind }
        switch sort {
        case .nearly:
            // Fewest stickers left to the next title first; finished collections go last.
            let left = { (c: StickerCollection) in c.isComplete(owned: owned) ? Int.max : c.nextGoal(owned) - c.ownedCount(owned) }
            return shown.sorted { left($0) < left($1) }
        case .owned: return shown.sorted { $0.ownedCount(owned) > $1.ownedCount(owned) }
        case .book: return shown
        }
    }

    /// The kind most of a collection's stickers are.
    static func kind(of collection: StickerCollection) -> Sticker.Category? {
        let counts = Dictionary(grouping: collection.stickerIDs.compactMap { StickerCatalog.byID[$0]?.category }) { $0 }.mapValues(\.count)
        return counts.max { $0.value < $1.value }?.key
    }

    /// Collected first, then the rest from the lightest, which is roughly the order they come.
    private func stickers(_ owned: Set<String>) -> [Sticker] {
        let shown = store.stickerBook.stickers.filter { kind == nil || $0.category == kind }
        let mine = shown.filter { owned.contains($0.id) }.sorted { $0.kg < $1.kg }
        let rest = shown.filter { !owned.contains($0.id) }.sorted { $0.kg < $1.kg }
        return mine + rest
    }

    var body: some View {
        let owned = store.ownedStickerIDs
        let progress = store.stickerBook.progress(owned: owned)
        let shownCollections = collections(owned)
        PGScreen {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("도감").font(PGFont.question)
                Spacer()
                Text("\(progress.owned) / \(progress.total.formatted())").font(.pg(size: 14, weight: .bold)).monospacedDigit().muted()
                Menu {
                    Picker("정렬", selection: $sort) {
                        Text("거의 완성 순").tag(Sort.nearly)
                        Text("많이 모은 순").tag(Sort.owned)
                        Text("컬렉션 순").tag(Sort.book)
                    }
                } label: { PGIconButtonLabel(systemName: "arrow.up.arrow.down") }
                .accessibilityLabel("컬렉션 정렬")
            }
            .padding(.top, 4)
            kindChips
            if !shownCollections.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(shownCollections) { collection in
                            NavigationLink { CollectionDetailView(collection: collection, store: store) } label: {
                                collectionCard(collection, owned: owned)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("collection.\(collection.id)")
                        }
                    }
                }
                .scrollClipDisabled()
            }
            StickerMasonry(stickers: stickers(owned), owned: owned) { selected = $0 }
                .id(kind)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
        .sheet(item: $selected) { sticker in
            StickerDetailSheet(sticker: sticker, earned: store.firstEarnedDate(of: sticker.id))
                .environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
    }

    private var kindChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                chip("전체", selected: kind == nil) { kind = nil }
                ForEach(kinds, id: \.self) { k in
                    chip(k.displayName, selected: kind == k) { kind = k }
                }
            }
        }
        .scrollClipDisabled()
        .accessibilityIdentifier("book.kinds")
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button { withAnimation(.snappy) { action() } } label: {
            Text(title).font(.pg(size: 13, weight: .bold)).lineLimit(1)
                .padding(.horizontal, 13).frame(height: 32)
                .foregroundStyle(selected ? theme.onAccent : theme.text)
                .background(selected ? AnyShapeStyle(theme.accentColor) : AnyShapeStyle(.primary.opacity(0.1)), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// Name, count and progress to the next title, small enough to sit three across.
    private func collectionCard(_ collection: StickerCollection, owned: Set<String>) -> some View {
        let count = collection.ownedCount(owned)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(collection.name).font(.pg(size: 14, weight: .bold)).lineLimit(1)
                Spacer(minLength: 6)
                Text("\(count) / \(collection.stickerIDs.count)").font(.pg(size: 11, weight: .bold)).monospacedDigit().muted()
            }
            PGBar(fraction: Double(count) / Double(collection.nextGoal(owned)), onCard: true)
            Text(collection.goalLine(owned)).font(.pg(size: 10.5)).lineLimit(1).minimumScaleFactor(0.85).muted()
        }
        .padding(12)
        .frame(width: 168, alignment: .leading)
        .background(.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
    }
}

/// Two columns of sticker cards whose heights follow the sticker's usual shape (vehicles and
/// aircraft wide and low, buildings tall), so the columns stagger like a photo board.
struct StickerMasonry: View {
    let stickers: [Sticker]
    let owned: Set<String>
    let onSelect: (Sticker) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            column(0)
            column(1)
        }
    }

    private func column(_ side: Int) -> some View {
        LazyVStack(spacing: 8) {
            ForEach(Array(stickers.enumerated()).filter { $0.offset % 2 == side }.map(\.element)) { sticker in
                card(sticker)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func card(_ sticker: Sticker) -> some View {
        let isOwned = owned.contains(sticker.id)
        return Button { if isOwned { onSelect(sticker) } } label: {
            VStack(alignment: .leading, spacing: 3) {
                Color.clear
                    .aspectRatio(1 / Self.heightRatio(sticker), contentMode: .fit)
                    .overlay {
                        StickerImage(sticker: sticker, locked: !isOwned).padding(6)
                            .shadow(color: .black.opacity(isOwned ? 0.35 : 0), radius: 2, y: 1)
                    }
                Text(isOwned ? sticker.nameKo : "???").font(.pg(size: 12, weight: .bold)).lineLimit(1)
                Text(sticker.kg.kgText).font(.pg(size: 10.5, weight: .semibold)).monospacedDigit().lineLimit(1).muted()
            }
            .padding(9)
            .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
            .opacity(isOwned ? 1 : 0.8)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isOwned ? "\(sticker.nameKo) \(sticker.kg.kgText)" : "잠긴 스티커 \(sticker.kg.kgText)")
    }

    /// Picture height over width. Read from the kind instead of the image file so 900 stickers need
    /// no image loading to lay out; the id varies it a little so neighbours differ.
    static func heightRatio(_ sticker: Sticker) -> Double {
        let jitter = Double(sticker.id.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF } % 5) * 0.06
        switch sticker.category {
        case .vehicle, .aircraft, .fighter, .ship, .carrier, .tank, .armored, .missile, .weapon, .military: return 0.62 + jitter / 2
        case .structure: return 1.25 + jitter
        default: return 0.82 + jitter
        }
    }
}

struct CollectionDetailView: View {
    @Environment(\.theme) private var theme
    let collection: StickerCollection
    let store: WorkoutStore
    @State private var selected: Sticker?

    var body: some View {
        let owned = store.ownedStickerIDs
        let stickers = collection.stickerIDs.compactMap { StickerCatalog.byID[$0] }.sorted { $0.kg < $1.kg }
        let count = collection.ownedCount(owned)
        PGScreen {
            HStack(alignment: .firstTextBaseline) {
                Text(collection.name).font(.pg(size: 28, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer()
                Text("\(count) / \(collection.stickerIDs.count)").font(.pg(size: 14, weight: .bold)).monospacedDigit().muted()
            }
            .padding(.top, 4)
            PGBar(fraction: Double(count) / Double(collection.nextGoal(owned)))
            Text(collection.goalLine(owned)).font(.pg(size: 12)).muted()
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 14) {
                ForEach(stickers) { sticker in
                    let isOwned = owned.contains(sticker.id)
                    Button { if isOwned { selected = sticker } } label: {
                        VStack(spacing: 4) {
                            StickerImage(sticker: sticker, locked: !isOwned)
                                .frame(height: 92)
                                .shadow(color: .black.opacity(isOwned ? 0.4 : 0), radius: 3, y: 2)
                            // Locked ones show their weight too, as a hint of what it takes.
                            Text(sticker.kg.kgText).font(.pg(size: 11, weight: .bold)).monospacedDigit()
                                .opacity(isOwned ? Theme.mutedOpacity : 0.35)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isOwned ? "\(sticker.nameKo) \(sticker.kg.kgText)" : "잠긴 스티커 \(sticker.kg.kgText)")
                }
            }
            .padding(.top, 6)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
        .sheet(item: $selected) { sticker in
            StickerDetailSheet(sticker: sticker, earned: store.firstEarnedDate(of: sticker.id))
                .environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
    }
}

extension StickerCollection {
    /// Stickers needed for the next title: half the set while the half title is still ahead, then all of it.
    func nextGoal(_ owned: Set<String>) -> Int {
        halfTitle != nil && ownedCount(owned) < halfCount ? halfCount : max(stickerIDs.count, 1)
    }

    /// "4종 모으면 칭호 발굴자", "7종 모두 모으면 칭호 레인저", or the title once complete.
    func goalLine(_ owned: Set<String>) -> String {
        if isComplete(owned: owned) { return "칭호 \(title) 받음" }
        if let halfTitle, ownedCount(owned) < halfCount { return "\(halfCount)종 모으면 칭호 \(halfTitle)" }
        return "\(stickerIDs.count)종 모두 모으면 칭호 \(title)"
    }
}

/// One owned sticker: name, big image, when it was earned, and the photo credit.
struct StickerDetailSheet: View {
    @Environment(\.theme) private var theme
    let sticker: Sticker
    let earned: Date?

    var body: some View {
        VStack(spacing: 12) {
            Text(sticker.nameKo).font(PGFont.question).padding(.top, 14)
            StickerImage(sticker: sticker).frame(width: 190, height: 170).rotationEffect(.degrees(-5))
                .shadow(color: .black.opacity(0.4), radius: 8, y: 5)
            Text(sticker.trivia ?? sticker.weightNote).font(PGFont.caption).muted().multilineTextAlignment(.center)
            HStack {
                Text("무게").font(.pg(size: 13)).muted()
                Spacer()
                Text(sticker.kg.kgText).font(.pg(size: 13, weight: .bold)).monospacedDigit()
                if let earned {
                    Spacer().frame(width: 12)
                    Text(earned.formatted(.ko.month().day())).font(.pg(size: 13, weight: .bold))
                }
            }
            .padding(.vertical, 10)
            .overlay(alignment: .top) { Divider().overlay(.primary.opacity(0.12)) }
            .overlay(alignment: .bottom) { Divider().overlay(.primary.opacity(0.12)) }
            ShareLink(item: "\(sticker.nameKo)  \(AppInfo.displayName)") { Label("공유", systemImage: "square.and.arrow.up") }
                .buttonStyle(PGButtonStyle(kind: .secondary))
            HStack(spacing: 10) {
                Text(sticker.isIllustration ? "\(AppInfo.displayName)이 만든 일러스트" : sticker.credit.artist).lineLimit(1)
                if !sticker.isIllustration { Text(sticker.credit.license); Text("배경 제거") }
            }
            .font(.pg(size: 10.5)).muted()
        }
        .padding(.horizontal, PGMetric.screenPadding).padding(.bottom, 16)
        .frame(maxWidth: .infinity)
        .foregroundStyle(theme.cardText)
        .background(theme.cardColor)
        .presentationDetents([.height(500)])
        .presentationDragIndicator(.visible)
        .presentationBackground(theme.cardColor)
    }
}
