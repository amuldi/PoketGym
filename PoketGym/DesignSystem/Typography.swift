import SwiftUI

import CoreText

/// Every font in the app comes from here. Titan One (numbers, titles) and Kaushan Script (wordmark,
/// one-word rewards) stand in for Piepie and Dreamboat; both are SIL OFL, licenses in Resources/Fonts.
enum PGFont {
    /// Big numbers and tab titles.
    static func display(_ size: CGFloat) -> Font { .custom("TitanOne", fixedSize: size) }

    /// Wordmark and one-word rewards ("New", "PR").
    static func script(_ size: CGFloat) -> Font { .custom("KaushanScript-Regular", fixedSize: size) }

    /// Registers the bundled fonts; call once at launch.
    static func register() {
        for name in ["TitanOne", "KaushanScript-Regular"] {
            guard let url = Bundle.main.url(forResource: name == "TitanOne" ? "TitanOne-Regular" : name, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    static let label = Font.system(size: 11, weight: .medium)
    /// Section heading: the one label that names a section.
    static let section = Font.system(size: 13, weight: .bold)
    static let caption = Font.system(size: 13)
    static let body = Font.system(size: 15)
    static let bodyBold = Font.system(size: 15, weight: .bold)
    static let title = Font.system(size: 17, weight: .bold)
    static let question = Font.system(size: 20, weight: .bold)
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
    static let sheetRadius: CGFloat = 32
}

extension FormatStyle where Self == Date.FormatStyle {
    /// Dates read in Korean everywhere ("10월 18일 토요일"), whatever the device region is.
    static var ko: Date.FormatStyle { Date.FormatStyle(locale: Locale(identifier: "ko_KR")) }
}
