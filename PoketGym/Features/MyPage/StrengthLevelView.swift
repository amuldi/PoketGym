import SwiftUI

/// Strength by body part, each from its best lift, and one overall level from all of them.
struct StrengthLevelView: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore

    var body: some View {
        let byLift = Dictionary(uniqueKeysWithValues: store.strengthAssessments.map { ($0.exerciseID, $0) })
        let parts = store.strengthByPart
        PGScreen {
            Text("스트렝스").font(PGFont.question).padding(.top, 4)
            overallCard(parts)
            ForEach(StrengthPart.allCases) { part in
                partCard(part, best: parts.first { $0.part == part }?.assessment, byLift: byLift)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
    }

    /// Big plate with a glow, the level name, and the five-step ladder with the current step lit.
    private func overallCard(_ parts: [(part: StrengthPart, assessment: StrengthAssessment)]) -> some View {
        let overall = store.overallStrengthLevel
        return VStack(spacing: 14) {
            Text("종합 레벨").font(PGFont.label).muted()
            ZStack {
                Circle().fill(RadialGradient(colors: [theme.accentColor.opacity(overall == nil ? 0 : 0.35), .clear],
                                             center: .center, startRadius: 4, endRadius: 90))
                    .frame(width: 190, height: 190)
                if let overall {
                    Image(overall.plateImageName).resizable().scaledToFit().frame(width: 118, height: 118)
                        .shadow(color: .black.opacity(0.35), radius: 8, y: 5)
                } else {
                    Image(StrengthLevel.beginner.plateImageName).resizable().scaledToFit().frame(width: 118, height: 118)
                        .saturation(0).opacity(0.25)
                }
            }
            .frame(height: 150)
            Text(overall?.displayName ?? "기록이 쌓이면 보여요").font(PGFont.display(overall == nil ? 18 : 34))
            HStack(spacing: 6) {
                ForEach(StrengthLevel.allCases, id: \.self) { level in
                    let reached = overall.map { level <= $0 } ?? false
                    VStack(spacing: 5) {
                        Image(level.plateImageName).resizable().scaledToFit().frame(width: 34, height: 34)
                            .saturation(reached ? 1 : 0).opacity(reached ? 1 : 0.22)
                            .scaleEffect(level == overall ? 1.18 : 1)
                        Text(level.displayName).font(.system(size: 10, weight: .bold)).opacity(level == overall ? 1 : 0.5)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            Text("\(parts.count) / \(StrengthPart.allCases.count)부위 측정").font(.system(size: 12)).muted()
        }
        .frame(maxWidth: .infinity)
        .pgCard()
        .accessibilityElement(children: .combine)
    }

    private func partCard(_ part: StrengthPart, best: StrengthAssessment?, byLift: [String: StrengthAssessment]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                if let best {
                    Image(best.level.plateImageName).resizable().scaledToFit().frame(width: 42, height: 42)
                } else {
                    Image(StrengthLevel.beginner.plateImageName).resizable().scaledToFit().frame(width: 42, height: 42).saturation(0).opacity(0.25)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(part.displayName).font(PGFont.title)
                    Text(best?.level.displayName ?? "기록 없음").font(.system(size: 12, weight: .bold)).muted()
                }
                Spacer()
                levelDots(best?.level)
            }
            ForEach(part.exerciseIDs, id: \.self) { id in liftRow(id, byLift[id]) }
        }
        .pgCard(padding: 12)
    }

    private func levelDots(_ level: StrengthLevel?) -> some View {
        HStack(spacing: 4) {
            ForEach(StrengthLevel.allCases, id: \.self) { l in
                Capsule().fill((level.map { l <= $0 } ?? false) ? theme.cardBar : Color.primary.opacity(0.18)).frame(width: 14, height: 6)
            }
        }
    }

    private func liftRow(_ id: String, _ a: StrengthAssessment?) -> some View {
        VStack(spacing: 5) {
            HStack {
                Text(StrengthStandards.displayName(exerciseID: id)).font(.system(size: 13, weight: .bold))
                Spacer()
                if let a {
                    Text("\(a.e1RM.formatted(.number.precision(.fractionLength(0))))kg").font(.system(size: 12, weight: .bold)).monospacedDigit()
                    if let next = a.next {
                        Text("\(next.level.displayName) +\(max(next.e1RM - a.e1RM, 0).formatted(.number.precision(.fractionLength(0))))kg")
                            .font(.system(size: 11)).monospacedDigit().muted()
                    }
                } else {
                    Text("기록 없음").font(.system(size: 12)).muted()
                }
            }
            if let a { PGBar(fraction: a.progressToNext, onCard: true) }
        }
    }
}
