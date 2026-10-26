import SwiftUI

/// Five colors define a theme (background, card, two accents, ink); everything else is derived from them.
struct Theme: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let background: UInt32
    let card: UInt32
    /// Point 1: start button, today marker.
    let accent: UInt32
    /// Point 2: muscle highlight, chart secondary, chips.
    let accent2: UInt32
    /// Darkest poster color; text on light surfaces.
    let ink: UInt32

    /// Text on dark surfaces.
    static let cream = UInt32(0xF6F3EC)
    /// Secondary text is the text color at this opacity; every theme keeps it at 4.5:1 or more.
    static let mutedOpacity = 0.8

    /// The same theme with the card color set to the background, for content drawn without a card.
    var onBackground: Theme {
        Theme(id: id, name: name, background: background, card: background, accent: accent, accent2: accent2, ink: ink)
    }

    // MARK: Derived colors

    var bg: Color { Color(hex: background) }
    var cardColor: Color { Color(hex: card) }
    var accentColor: Color { Color(hex: accent) }
    var accent2Color: Color { Color(hex: accent2) }

    /// Text on the background / on a card / on the accents.
    var text: Color { Color(hex: textHex(on: background)) }
    var cardText: Color { Color(hex: textHex(on: card)) }
    var onAccent: Color { Color(hex: textHex(on: accent)) }

    /// Muscle highlight: accent 2, or the default heat red when accent 2 is pale or gray (such a tint is invisible on the gray body).
    var heat: Color { Self.chroma(accent2) < 0.3 ? .heat : accent2Color }

    /// Round action button on the background: the accent when it stands out there, otherwise the card color.
    var actionFill: Color { Color(hex: Self.contrast(accent, background) >= 3 ? accent : card) }
    var onActionFill: Color { Color(hex: textHex(on: Self.contrast(accent, background) >= 3 ? accent : card)) }

    /// Progress and check color on a card, and on the background: the accent when it stands out
    /// (contrast 2.8 or more), otherwise the text color.
    var cardBar: Color { Color(hex: Self.contrast(accent, card) >= 2.8 ? accent : textHex(on: card)) }
    var bgBar: Color { Color(hex: Self.contrast(accent, background) >= 2.8 ? accent : textHex(on: background)) }

    /// A light background needs light-mode system chrome (sheets, keyboards, text fields).
    var isLight: Bool { Self.luminance(background) > 0.4 }
    var colorScheme: ColorScheme { isLight ? .light : .dark }

    // MARK: Contrast math

    /// The theme's ink or cream, whichever reads better on `hex`.
    func textHex(on hex: UInt32) -> UInt32 {
        Self.contrast(hex, ink) >= Self.contrast(hex, Self.cream) ? ink : Self.cream
    }

    /// `foreground` drawn at `opacity` over `backdrop`.
    static func blend(_ foreground: UInt32, over backdrop: UInt32, opacity: Double) -> UInt32 {
        func channel(_ shift: UInt32) -> UInt32 {
            let f = Double((foreground >> shift) & 0xFF), b = Double((backdrop >> shift) & 0xFF)
            return UInt32((f * opacity + b * (1 - opacity)).rounded())
        }
        return channel(16) << 16 | channel(8) << 8 | channel(0)
    }

    static func chroma(_ hex: UInt32) -> Double {
        let c = [(hex >> 16) & 0xFF, (hex >> 8) & 0xFF, hex & 0xFF].map { Double($0) / 255 }
        return c.max()! - c.min()!
    }

    static func luminance(_ hex: UInt32) -> Double {
        func channel(_ shift: UInt32) -> Double {
            let c = Double((hex >> shift) & 0xFF) / 255
            return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)
    }

    static func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        let (x, y) = (luminance(a), luminance(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }
}

extension Theme {
    /// The app has one look.
    static let `default` = Theme(id: "MONO", name: "모노", background: 0x0D0D0E, card: 0x222325, accent: 0xF4F4F2, accent2: 0x9A9DA1, ink: 0x0D0D0E)
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    /// The one muscle color; intensity is expressed with opacity, never with a different hue.
    static let heat = Color(hex: 0xE8452C)
}

private struct ThemeKey: EnvironmentKey {
    static let defaultValue = Theme.default
}

extension EnvironmentValues {
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

