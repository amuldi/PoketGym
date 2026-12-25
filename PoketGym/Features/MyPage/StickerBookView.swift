import SwiftUI

/// Sticker book, picture first: kind chips on top, then every
/// sticker five across. Ones not collected yet show as silhouettes with their weight.
struct StickerBookView: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    @State private var kind: Sticker.Category?
    @State private var selected: Sticker?
    @State private var query = ""

    /// Kinds that have stickers, in book order (animals and dinosaurs first).
    private var kinds: [Sticker.Category] {
        let present = Set(store.stickerBook.stickers.map(\.category))
        return Sticker.Category.allCases.filter(present.contains).enumerated()
            .sorted { ($0.element.bookRank, $0.offset) < ($1.element.bookRank, $1.offset) }.map(\.element)
    }

    /// The kind most of a collection's stickers are.
    static func kind(of collection: StickerCollection) -> Sticker.Category? {
        let counts = Dictionary(grouping: collection.stickerIDs.compactMap { StickerCatalog.byID[$0]?.category }) { $0 }.mapValues(\.count)
        return counts.max { $0.value < $1.value }?.key
    }

    /// Collected first, then the rest from the lightest, which is roughly the order they come.
    private func stickers(_ owned: Set<String>) -> [Sticker] {
        let shown = store.stickerBook.stickers.filter { kind == nil || $0.category == kind }
        // Searching matches collected stickers by name only, so locked ones stay a surprise.
        let q = query.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty {
            return shown.filter { owned.contains($0.id) && $0.nameKo.localizedCaseInsensitiveContains(q) }.sorted { $0.kg < $1.kg }
        }
        let mine = shown.filter { owned.contains($0.id) }.sorted { $0.kg < $1.kg }
        let rest = shown.filter { !owned.contains($0.id) }.sorted { $0.kg < $1.kg }
        return mine + rest
    }

    var body: some View {
        let owned = store.ownedStickerIDs
        let progress = store.stickerBook.progress(owned: owned)
        PGScreen {
            VStack(alignment: .leading, spacing: 8) {
                Text("도감").font(PGFont.question).padding(.top, 4)
                searchField
                kindChips
                Text("\(progress.owned) / \(progress.total.formatted())").font(.pg(size: 12, weight: .bold)).monospacedDigit().muted()
                    .padding(.top, 4)
                let found = stickers(owned)
                if found.isEmpty && !query.isEmpty {
                    Text("찾는 스티커가 없어요").font(.pg(size: 14)).muted().frame(maxWidth: .infinity).padding(.top, 40)
                } else {
                    StickerMasonry(stickers: found, owned: owned) { selected = $0 }
                        .id(kind)
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
        .sheet(item: $selected) { sticker in
            StickerDetailSheet(sticker: sticker, earned: store.firstEarnedDate(of: sticker.id))
                .environment(\.theme, theme).preferredColorScheme(theme.colorScheme)
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").font(.pg(size: 14, weight: .bold)).muted()
            TextField("스티커 이름 검색", text: $query)
                .font(.pg(size: 15)).submitLabel(.search)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            if !query.isEmpty {
                Button { query = "" } label: { Image(systemName: "xmark.circle.fill").muted() }
                    .buttonStyle(.plain).accessibilityLabel("검색어 지우기")
            }
        }
        .padding(.horizontal, 12).frame(height: 40)
        .background(.primary.opacity(0.08), in: Capsule())
        .accessibilityIdentifier("book.search")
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
}

/// Five small stickers per row; locked ones stay silhouettes. Tapping an owned one opens its detail.
struct StickerMasonry: View {
    let stickers: [Sticker]
    let owned: Set<String>
    let onSelect: (Sticker) -> Void

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 5), spacing: 10) {
            ForEach(stickers) { sticker in
                cell(sticker)
            }
        }
    }

    private func cell(_ sticker: Sticker) -> some View {
        let isOwned = owned.contains(sticker.id)
        return Button { if isOwned { onSelect(sticker) } } label: {
            VStack(spacing: 2) {
                StickerImage(sticker: sticker, locked: !isOwned)
                    .frame(height: 54)
                    .shadow(color: .black.opacity(isOwned ? 0.35 : 0), radius: 2, y: 1)
                Text(isOwned ? sticker.nameKo : "???").font(.pg(size: 11, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
                Text(sticker.kg.kgText).font(.pg(size: 11, weight: .bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                    .opacity(isOwned ? Theme.mutedOpacity : 0.35)
            }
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
    /// Stickers needed to finish the set.
    func nextGoal(_ owned: Set<String>) -> Int { max(stickerIDs.count, 1) }

    /// "10종 모두 모으면 완성", or "완성" once every sticker is owned.
    func goalLine(_ owned: Set<String>) -> String {
        isComplete(owned: owned) ? "완성" : "\(stickerIDs.count)종 모두 모으면 완성"
    }
}

/// One owned sticker: name, big image, when it was earned, and the photo credit.
struct StickerDetailSheet: View {
    @Environment(\.theme) private var theme
    let sticker: Sticker
    let earned: Date?

    var body: some View {
        VStack(spacing: 8) {
            Text(sticker.nameKo).font(PGFont.question).padding(.top, 10)
            StickerImage(sticker: sticker).frame(width: 150, height: 120).rotationEffect(.degrees(-5))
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
            .padding(.vertical, 8)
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
        .padding(.horizontal, PGMetric.screenPadding).padding(.bottom, 12)
        .frame(maxWidth: .infinity)
        .foregroundStyle(theme.cardText)
        .background(theme.cardColor)
        .presentationDetents([.height(400)])
        .presentationDragIndicator(.visible)
        .presentationBackground(theme.cardColor)
    }
}
