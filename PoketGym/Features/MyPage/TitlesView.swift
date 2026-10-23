import SwiftUI

/// Earned titles, the three closest ones with progress, and the rest folded away.
struct TitlesView: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    @State private var showLocked = true
    @AppStorage(StickerTitles.featuredKey) private var featuredID = ""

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
                Text("\(earnedIDs.count) / \(titles.count)").font(.pg(size: 14, weight: .bold)).monospacedDigit().muted()
            }
            .padding(.top, 4)
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text("받은 칭호").font(PGFont.section)
                    Spacer()
                    if !earnedIDs.isEmpty { Text("눌러서 대표 칭호로").font(.pg(size: 11)).muted() }
                }
                if earnedIDs.isEmpty {
                    Text("스티커를 모으면 칭호를 받아요").font(PGFont.bodyBold)
                } else {
                    let featured = StickerTitles.featured(id: featuredID, earned: store.earnedTitles)
                    FlowLayout(spacing: 6) {
                        ForEach(titles.filter { earnedIDs.contains($0.id) }) { title in
                            let on = title.id == featured?.id
                            Button { featuredID = title.id } label: {
                                HStack(spacing: 4) {
                                    if on { Text("대표").font(.pg(size: 10, weight: .black)).opacity(0.7) }
                                    Text(title.name).font(.pg(size: 11.5, weight: .bold)).lineLimit(1)
                                }
                                .padding(.horizontal, 10).padding(.vertical, 5)
                                .foregroundStyle(on ? theme.onAccent : theme.cardText)
                                .background(on ? AnyShapeStyle(theme.accentColor) : AnyShapeStyle(.primary.opacity(0.12)), in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .sensoryFeedback(.selection, trigger: on)
                            .accessibilityLabel(on ? "\(title.name), 대표 칭호" : title.name)
                            .accessibilityHint(on ? "" : "눌러서 대표 칭호로 정하기")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .pgCard()
            if !locked.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("가까운 칭호").font(PGFont.section)
                    ForEach(locked.prefix(3), id: \.0.id) { title, p in
                        VStack(spacing: 5) {
                            HStack {
                                Text(title.name).font(.pg(size: 15, weight: .bold))
                                Spacer()
                                Text(p.label).font(.pg(size: 12, weight: .bold)).monospacedDigit().muted()
                            }
                            PGBar(fraction: p.fraction, onCard: true)
                            Text(title.requirement).font(.pg(size: 11)).muted().frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .pgCard()
                if locked.count > 3 {
                    Button { withAnimation(.snappy) { showLocked.toggle() } } label: {
                        HStack {
                            Text("잠긴 칭호 \(locked.count - 3)개").font(.pg(size: 14, weight: .bold))
                            Spacer()
                            Image(systemName: "chevron.down").rotationEffect(.degrees(showLocked ? 180 : 0)).font(.pg(size: 12, weight: .bold)).opacity(0.5)
                        }
                        .padding(.horizontal, 6).frame(minHeight: 44)
                    }
                    .padding(.bottom, showLocked ? -16 : 0)
                    if showLocked {
                        VStack(spacing: 0) {
                            ForEach(Array(locked.dropFirst(3)), id: \.0.id) { title, _ in
                                HStack {
                                    Text(title.name).font(.pg(size: 14, weight: .bold))
                                    Spacer()
                                    Text(title.requirement).font(.pg(size: 11)).muted().lineLimit(1)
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
