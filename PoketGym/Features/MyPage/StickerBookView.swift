import SwiftUI

/// Sticker book: collections closest to their next title first, each with progress.
struct StickerBookView: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    @State private var sort: Sort = .nearly

    enum Sort: Hashable { case nearly, owned, book }

    private var collections: [StickerCollection] {
        let owned = store.ownedStickerIDs
        switch sort {
        case .nearly:
            // Fewest stickers left to the next title first; finished collections go last.
            return StickerCollections.all.sorted { a, b in
                let left = { (c: StickerCollection) in c.isComplete(owned: owned) ? Int.max : c.nextGoal(owned) - c.ownedCount(owned) }
                return left(a) < left(b)
            }
        case .owned: return StickerCollections.all.sorted { $0.ownedCount(owned) > $1.ownedCount(owned) }
        case .book: return StickerCollections.all
        }
    }

    var body: some View {
        let owned = store.ownedStickerIDs
        let progress = store.stickerBook.progress(owned: owned)
        PGScreen {
            HStack(alignment: .firstTextBaseline) {
                Text("도감").font(PGFont.question)
                Spacer()
                Text("\(progress.owned) / \(progress.total.formatted())").font(.pg(size: 14, weight: .bold)).monospacedDigit().muted()
            }
            .padding(.top, 4)
            PGSegment(options: [(Sort.nearly, "거의 완성"), (.owned, "많이 모은 순"), (.book, "컬렉션 순")], selection: $sort)
            ForEach(collections) { collection in
                NavigationLink { CollectionDetailView(collection: collection, store: store) } label: {
                    card(collection, owned: owned)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("collection.\(collection.id)")
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
    }

    private func card(_ collection: StickerCollection, owned: Set<String>) -> some View {
        let count = collection.ownedCount(owned)
        let goal = collection.nextGoal(owned)
        let shown = collection.stickerIDs.filter(owned.contains).prefix(4).compactMap { StickerCatalog.byID[$0] }
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline) {
                    Text(collection.name).font(PGFont.title).lineLimit(1)
                    Spacer()
                    Text("\(count) / \(collection.stickerIDs.count)").font(.pg(size: 12, weight: .bold)).monospacedDigit().muted()
                }
                PGBar(fraction: Double(count) / Double(goal), onCard: true)
                Text(collection.goalLine(owned)).font(.pg(size: 11)).muted()
            }
            ZStack {
                if shown.isEmpty {
                    Image("Brand/silhouette").renderingMode(.template).resizable().scaledToFit().foregroundStyle(.primary.opacity(0.14))
                        .frame(width: 40, height: 52)
                }
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, sticker in
                    Image(sticker.imageName).resizable().scaledToFit().frame(width: 42, height: 42)
                        .rotationEffect(.degrees([-9, 8, -4, 10][index]))
                        .shadow(color: .black.opacity(0.4), radius: 1.5, y: 1)
                        .offset(x: CGFloat(index - 1) * 12, y: CGFloat(index % 2) * 6 - 3)
                }
            }
            .frame(width: 78, height: 56)
        }
        .pgCard(padding: 12)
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
                Text(sticker.isIllustration ? "직접 그린 일러스트" : sticker.credit.artist).lineLimit(1)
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
