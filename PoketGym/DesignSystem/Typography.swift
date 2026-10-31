import SwiftUI
import UIKit

import CoreText

/// Every font in the app comes from here. Titan One (numbers, titles) and Kaushan Script (wordmark,
/// one-word rewards) stand in for Piepie and Dreamboat; both are SIL OFL, licenses in Resources/Fonts.
enum PGFont {
    /// Big numbers and tab titles. Follows the text size setting up to 15% for numbers up to 40 pt;
    /// the hero numbers above that are already large and sit in fixed layouts.
    static func display(_ size: CGFloat) -> Font {
        guard size <= 40 else { return .custom("TitanOne", fixedSize: size) }
        let scaled = min(UIFontMetrics(forTextStyle: .body).scaledValue(for: size), size * 1.15)
        return .custom("TitanOne", fixedSize: max(scaled, size))
    }

    /// Wordmark and one-word rewards ("New", "PR").
    static func script(_ size: CGFloat) -> Font { .custom("KaushanScript-Regular", fixedSize: size) }

    /// Registers the bundled fonts; call once at launch.
    static func register() {
        for name in ["TitanOne", "KaushanScript-Regular"] {
            guard let url = Bundle.main.url(forResource: name == "TitanOne" ? "TitanOne-Regular" : name, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    static var label: Font { Font.pg(size: 11, weight: .medium) }
    /// Section heading: the one label that names a section.
    static var section: Font { Font.pg(size: 13, weight: .bold) }
    static var caption: Font { Font.pg(size: 13) }
    static var body: Font { Font.pg(size: 15) }
    static var bodyBold: Font { Font.pg(size: 15, weight: .bold) }
    static var title: Font { Font.pg(size: 17, weight: .bold) }
    static var question: Font { Font.pg(size: 20, weight: .bold) }
}

extension Font {
    /// `Font.system(size:)` that follows the user's text size setting. Text is never smaller than 11 pt, and
    /// grows at most 30%, so fixed-height rows and the tab bar keep their shape at the largest sizes.
    static func pg(size: CGFloat, weight: Font.Weight? = nil, design: Font.Design? = nil) -> Font {
        let base = max(size, 11)
        let scaled = min(UIFontMetrics(forTextStyle: .body).scaledValue(for: base), base * 1.3)
        return .system(size: scaled, weight: weight ?? .regular, design: design ?? .default)
    }
}

/// Spacing and corner scale. Four spacing values only: screen side 20, between sections 32,
/// inside a section 12, inside a card 16. Cards are the only large rounded shape.
enum PGMetric {
    static let screenPadding: CGFloat = 20
    static let sectionGap: CGFloat = 32
    static let gap: CGFloat = 12
    static let cardPadding: CGFloat = 16
    /// Tab bar height plus breathing room, so the last section never sits under the bar.
    static let tabBarClearance: CGFloat = 100
    static let cardRadius: CGFloat = 24
    static let tileRadius: CGFloat = 16
}

extension FormatStyle where Self == Date.FormatStyle {
    /// Dates read in Korean everywhere ("10월 18일 토요일"), whatever the device region is.
    static var ko: Date.FormatStyle { Date.FormatStyle(locale: Locale(identifier: "ko_KR")) }
}
