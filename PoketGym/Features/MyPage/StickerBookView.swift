import SwiftUI

/// Sticker book: collections in book order (animals and dinosaurs first), each with progress.
struct StickerBookView: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    @State private var sort: Sort = .book

    enum Sort: Hashable { case book, owned }

    private var collections: [StickerCollection] {
        let owned = store.ownedStickerIDs
        switch sort {
        case .book: return StickerCollections.all
        case .owned: return StickerCollections.all.sorted { $0.ownedCount(owned) > $1.ownedCount(owned) }
        }
    }

    var body: some View {
        let owned = store.ownedStickerIDs
        let progress = store.stickerBook.progress(owned: owned)
        PGScreen {
            HStack(alignment: .firstTextBaseline) {
                Text("도감").font(PGFont.question)
                Spacer()
                Text("\(progress.owned) / \(progress.total.formatted())").font(.system(size: 14, weight: .bold)).monospacedDigit().muted()
            }
            .padding(.top, 4)
            PGSegment(options: [(Sort.book, "기본"), (.owned, "많이 모은 순")], selection: $sort)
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
        let goal = collection.halfTitle != nil && count < collection.halfCount ? collection.halfCount : collection.stickerIDs.count
        let shown = collection.stickerIDs.filter(owned.contains).prefix(4).compactMap { StickerCatalog.byID[$0] }
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline) {
                    Text(collection.name).font(PGFont.title).lineLimit(1)
                    Spacer()
                    Text("\(count) / \(collection.stickerIDs.count)").font(.system(size: 12, weight: .bold)).monospacedDigit().muted()
                }
                PGBar(fraction: Double(count) / Double(goal), onCard: true)
                Text(count >= collection.stickerIDs.count ? collection.title : "다 모으면 \(collection.title)")
                    .font(.system(size: 11)).muted()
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
                Text(collection.name).font(.system(size: 28, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer()
                PGNumber(value: "\(count) / \(collection.stickerIDs.count)", unit: nil, size: 16)
            }
            .padding(.top, 4)
            PGBar(fraction: Double(count) / Double(max(collection.stickerIDs.count, 1)))
            Text(count >= collection.stickerIDs.count ? collection.title : "다 모으면 \(collection.title)").font(.system(size: 12)).muted()
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 14) {
                ForEach(stickers) { sticker in
                    let isOwned = owned.contains(sticker.id)
                    Button { if isOwned { selected = sticker } } label: {
                        VStack(spacing: 4) {
                            StickerImage(sticker: sticker, locked: !isOwned)
                                .frame(height: 92)
                                .shadow(color: .black.opacity(isOwned ? 0.4 : 0), radius: 3, y: 2)
                            Text(isOwned ? sticker.kg.kgText : " ").font(.system(size: 11, weight: .bold)).monospacedDigit().muted()
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isOwned ? "\(sticker.nameKo) \(sticker.kg.kgText)" : "잠긴 스티커")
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
                Text("무게").font(.system(size: 13)).muted()
                Spacer()
                Text(sticker.kg.kgText).font(.system(size: 13, weight: .bold)).monospacedDigit()
                if let earned {
                    Spacer().frame(width: 12)
                    Text(earned.formatted(.ko.month().day())).font(.system(size: 13, weight: .bold))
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
            .font(.system(size: 10.5)).muted()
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
