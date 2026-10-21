import SwiftUI

/// Earned titles, the three closest ones with progress, and the rest folded away.
struct TitlesView: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    @State private var showLocked = true

    var body: some View {
        let titles = StickerTitles.all()
        let progress = store.titleProgress
        let earnedIDs = Set(store.earnedTitles.map(\.id))
        let locked = titles.filter { !earnedIDs.contains($0.id) }
            .map { ($0, StickerTitles.progress(of: $0, progress)) }
            .sorted { $0.1.fraction > $1.1.fraction }
        PGScreen {
            HStack(alignment: .firstTextBaseline) {
                Text("칭호").font(PGFont.question)
                Spacer()
                Text("\(earnedIDs.count) / \(titles.count)").font(.system(size: 14, weight: .bold)).monospacedDigit().muted()
            }
            .padding(.top, 4)
            VStack(alignment: .leading, spacing: 10) {
                Text("받은 칭호").font(PGFont.label).muted()
                if earnedIDs.isEmpty {
                    Text("스티커를 모으면 칭호를 받아요").font(PGFont.bodyBold)
                } else {
                    let names = titles.filter { earnedIDs.contains($0.id) }.map(\.name)
                    ChipFlow(items: names, highlight: names.last)
                }
            }
            .pgCard()
            if !locked.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("가까운 칭호").font(PGFont.label).muted()
                    ForEach(locked.prefix(3), id: \.0.id) { title, p in
                        VStack(spacing: 5) {
                            HStack {
                                Text(title.name).font(.system(size: 15, weight: .bold))
                                Spacer()
                                Text(p.label).font(.system(size: 12, weight: .bold)).monospacedDigit().muted()
                            }
                            PGBar(fraction: p.fraction, onCard: true)
                            Text(title.requirement).font(.system(size: 11)).muted().frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .pgCard()
                if locked.count > 3 {
                    Button { withAnimation(.snappy) { showLocked.toggle() } } label: {
                        HStack {
                            Text("잠긴 칭호 \(locked.count - 3)개").font(.system(size: 14, weight: .bold))
                            Spacer()
                            Image(systemName: "chevron.down").rotationEffect(.degrees(showLocked ? 180 : 0)).font(.system(size: 12, weight: .bold)).opacity(0.5)
                        }
                        .padding(.horizontal, 6).frame(minHeight: 44)
                    }
                    if showLocked {
                        VStack(spacing: 0) {
                            ForEach(Array(locked.dropFirst(3)), id: \.0.id) { title, _ in
                                HStack {
                                    Text(title.name).font(.system(size: 14, weight: .bold))
                                    Spacer()
                                    Text(title.requirement).font(.system(size: 11)).muted().lineLimit(1)
                                }
                                .frame(minHeight: 38)
                            }
                        }
                        .pgCard(padding: 12)
                    }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
    }
}
