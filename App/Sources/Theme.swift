import LockInCore
import SwiftUI

/// Colours by role. Views use these roles only – never raw colours.
enum Theme {
    static let bg = Color(hex: 0xFBF7FF)
    static let surface = Color.white
    static let fill = Color(hex: 0xEFE8F7)
    static let text = Color(hex: 0x231B2E)
    static let text2 = Color(hex: 0x675C73)
    static let accent = Color(hex: 0x5B34A8)
    static let accentSoft = Color(hex: 0xEDE5FA)
    static let positive = Color(hex: 0x1A7A50)
    static let positiveSoft = Color(hex: 0xDDF3E9)
    static let caution = Color(hex: 0x8A4B00)
    static let cautionSoft = Color(hex: 0xFFF2C7)
    static let negative = Color(hex: 0xB3261E)
    static let controlOff = Color(hex: 0x9A8FA6)

    static let radiusCard: CGFloat = 20
    static let radiusControl: CGFloat = 14
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundColor(.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Theme.accent.opacity(configuration.isPressed ? 0.8 : 1),
                        in: RoundedRectangle(cornerRadius: Theme.radiusControl, style: .continuous))
    }
}

extension Level {
    /// One colour per level, so a task's level is easy to spot.
    var colour: Color {
        switch self {
        case .day: return Color(hex: 0x2F6FB8)
        case .week: return Color(hex: 0x1A7A50)
        case .month: return Color(hex: 0xB0541A)
        case .year: return Color(hex: 0x5B34A8)
        }
    }

    var systemImage: String {
        switch self {
        case .day: return "sun.max"
        case .week: return "calendar.badge.clock"
        case .month: return "calendar"
        case .year: return "flag"
        }
    }
}
