import CoreText
import LockInCore
import SwiftUI

/// Colours by role. Views use these roles only – never raw colours.
/// A dark, high-contrast look: near-black, electric lime for progress and actions, orange for the streak.
enum Theme {
    static let bg = Color(hex: 0x0E0B12)
    static let surface = Color(hex: 0x1C1724)
    /// Progress-bar tracks, dividers and empty chain days.
    static let fill = Color(hex: 0x2E2738)
    static let text = Color.white
    static let text2 = Color(hex: 0xA99DB8)
    static let accent = Color(hex: 0xD7FF3A)
    /// Text and icons on the accent colour.
    static let onAccent = Color(hex: 0x0E0B12)
    /// Small labels on the accent colour.
    static let onAccent2 = Color(hex: 0x3A4A00)
    static let flame = Color(hex: 0xFF7A1A)
    static let positive = accent
    static let caution = flame
    static let negative = Color(hex: 0xFF6B5E)
    static let controlOff = Color(hex: 0x6E6280)

    static let radiusCard: CGFloat = 18
    static let radiusControl: CGFloat = 14
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

/// Barlow for text, Barlow Condensed ExtraBold Italic for the big headings. Both are bundled (SIL Open Font License)
/// and registered when the app starts; if one is missing the system font is used instead.
enum AppFont {
    static let files = ["Barlow-Regular", "Barlow-Medium", "Barlow-SemiBold", "Barlow-Bold", "Barlow-ExtraBold",
                        "BarlowCondensed-ExtraBoldItalic"]

    static func register() {
        for name in files {
            guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    enum Weight: String {
        case regular = "Barlow-Regular"
        case medium = "Barlow-Medium"
        case semibold = "Barlow-SemiBold"
        case bold = "Barlow-Bold"
        case extrabold = "Barlow-ExtraBold"
    }
}

extension Font {
    /// The slanted, condensed heading font. Scales with the user's text size.
    static func display(_ size: CGFloat, relativeTo style: Font.TextStyle = .largeTitle) -> Font {
        .custom("BarlowCondensed-ExtraBoldItalic", size: size, relativeTo: style)
    }

    static func barlow(_ size: CGFloat, _ weight: AppFont.Weight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(weight.rawValue, size: size, relativeTo: style)
    }
}

extension View {
    /// Small spaced-out capitals: "THE ONE THING", "TODAY".
    func capsLabel(_ colour: Color = Theme.text2) -> some View {
        font(.barlow(12, .extrabold, relativeTo: .caption))
            .tracking(1.6)
            .textCase(.uppercase)
            .foregroundColor(colour)
    }

    /// A dark rounded card.
    func card(padding: CGFloat = 16) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous).stroke(Theme.fill, lineWidth: 1))
    }
}

/// Lime, full width, capitals: the main action on a screen.
struct PrimaryButtonStyle: ButtonStyle {
    var background: Color = Theme.accent
    var foreground: Color = Theme.onAccent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.barlow(16, .extrabold, relativeTo: .headline))
            .tracking(1.2)
            .textCase(.uppercase)
            .foregroundColor(foreground)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(background.opacity(configuration.isPressed ? 0.8 : 1),
                        in: RoundedRectangle(cornerRadius: Theme.radiusControl, style: .continuous))
    }
}

extension Level {
    /// One colour per level, so a task's level is easy to spot. All readable on the dark background.
    var colour: Color {
        switch self {
        case .day: return Color(hex: 0x6CB8FF)
        case .week: return Color(hex: 0x7EE0A1)
        case .month: return Color(hex: 0xFFA24C)
        case .year: return Color(hex: 0xC59BFF)
        }
    }

    /// "1 day", "3 weeks".
    func count(_ n: Int) -> String { "\(n) \(rawValue)\(n == 1 ? "" : "s")" }

    var systemImage: String {
        switch self {
        case .day: return "sun.max"
        case .week: return "calendar.badge.clock"
        case .month: return "calendar"
        case .year: return "flag"
        }
    }
}
