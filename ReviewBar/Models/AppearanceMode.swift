import SwiftUI

enum AppearanceMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case automatic
    case light
    case dark
    case glass

    var id: String { rawValue }

    var title: String {
        switch self {
        case .automatic: "Automatic"
        case .light: "Light"
        case .dark: "Dark"
        case .glass: "Glass"
        }
    }

    var description: String {
        switch self {
        case .automatic: "Follows macOS light and dark appearance"
        case .light: "Crisp light panel with neon status rings"
        case .dark: "Pure black hardware surface (#000000)"
        case .glass: "Smoked black translucent glass"
        }
    }
}

enum ResolvedAppearance: Equatable, Sendable {
    case light
    case dark
    case glass

    static func resolve(
        mode: AppearanceMode,
        systemColorScheme: ColorScheme,
        reduceTransparency: Bool
    ) -> ResolvedAppearance {
        switch mode {
        case .automatic:
            return systemColorScheme == .dark ? .dark : .light
        case .light:
            return .light
        case .dark:
            return .dark
        case .glass:
            return reduceTransparency ? .dark : .glass
        }
    }
}

/// Canonical neon hardware status colors shared by the Island and Popover rings.
enum StatusColorPalette {
    static let green = Color(red: 0x30 / 255.0, green: 0xD1 / 255.0, blue: 0x58 / 255.0)   // #30D158
    static let yellow = Color(red: 0xFF / 255.0, green: 0xD6 / 255.0, blue: 0x0A / 255.0)  // #FFD60A
    static let blue = Color(red: 0x64 / 255.0, green: 0xD2 / 255.0, blue: 0xFF / 255.0)    // #64D2FF
    static let red = Color(red: 0xFF / 255.0, green: 0x45 / 255.0, blue: 0x3A / 255.0)     // #FF453A
    static let gray = Color(red: 0x8E / 255.0, green: 0x8E / 255.0, blue: 0x93 / 255.0)    // #8E8E93

    static func ringColor(for status: ReviewStatus) -> Color {
        switch status {
        case .ready, .live: green
        case .inReview: yellow
        case .waiting: blue
        case .rejected: red
        case .draft: gray
        }
    }
}

struct PillStyle: Sendable {
    let text: Color
    let background: Color
    let border: Color
}

struct ThemePalette: Sendable {
    let resolved: ResolvedAppearance
    let increaseContrast: Bool

    var preferredColorScheme: ColorScheme {
        switch resolved {
        case .light: .light
        case .dark, .glass: .dark
        }
    }

    var isDarkSurface: Bool {
        resolved != .light
    }

    var opaqueBackground: Color {
        switch resolved {
        case .light:
            Color(red: 0xF5 / 255.0, green: 0xF5 / 255.0, blue: 0xF7 / 255.0)
        case .dark:
            Color.black
        case .glass:
            Color.clear
        }
    }

    var glassTintOpacity: Double {
        increaseContrast ? 0.72 : 0.58
    }

    var primaryText: Color {
        switch resolved {
        case .light:
            Color(red: 0x0B / 255.0, green: 0x0B / 255.0, blue: 0x0D / 255.0)
        case .dark, .glass:
            Color.white
        }
    }

    var secondaryText: Color {
        switch resolved {
        case .light:
            Color(red: 0x52 / 255.0, green: 0x52 / 255.0, blue: 0x5A / 255.0)
        case .dark:
            Color.white.opacity(increaseContrast ? 0.72 : 0.56)
        case .glass:
            Color.white.opacity(increaseContrast ? 0.80 : 0.66)
        }
    }

    var tertiaryText: Color {
        switch resolved {
        case .light:
            Color(red: 0x74 / 255.0, green: 0x74 / 255.0, blue: 0x7E / 255.0)
        case .dark:
            Color.white.opacity(increaseContrast ? 0.56 : 0.40)
        case .glass:
            Color.white.opacity(increaseContrast ? 0.66 : 0.50)
        }
    }

    var divider: Color {
        switch resolved {
        case .light:
            Color.black.opacity(0.08)
        case .dark:
            Color.white.opacity(0.10)
        case .glass:
            Color.white.opacity(0.14)
        }
    }

    /// Hairline separators and the track line (white ~6% on dark surfaces).
    var hairline: Color {
        switch resolved {
        case .light: Color.black.opacity(0.08)
        case .dark: Color.white.opacity(0.08)
        case .glass: Color.white.opacity(0.10)
        }
    }

    var heroCardBackground: Color {
        switch resolved {
        case .light:
            Color.white
        case .dark:
            Color(red: 0x10 / 255.0, green: 0x10 / 255.0, blue: 0x12 / 255.0)
        case .glass:
            Color.black.opacity(increaseContrast ? 0.54 : 0.42)
        }
    }

    var heroCardBorder: Color {
        switch resolved {
        case .light:
            Color.black.opacity(0.07)
        case .dark:
            Color.white.opacity(0.10)
        case .glass:
            Color.white.opacity(0.15)
        }
    }

    var ringTrack: Color {
        switch resolved {
        case .light:
            Color.black.opacity(0.10)
        case .dark:
            Color(red: 0x22 / 255.0, green: 0x22 / 255.0, blue: 0x25 / 255.0)
        case .glass:
            Color.white.opacity(0.16)
        }
    }

    var rowHoverBackground: Color {
        switch resolved {
        case .light:
            Color.black.opacity(0.045)
        case .dark:
            Color.white.opacity(0.08)
        case .glass:
            Color.white.opacity(0.12)
        }
    }

    var bannerBackground: Color {
        switch resolved {
        case .light:
            Color.black.opacity(0.05)
        case .dark:
            Color.white.opacity(0.09)
        case .glass:
            Color.black.opacity(0.34)
        }
    }

    func ringColor(for status: ReviewStatus) -> Color {
        StatusColorPalette.ringColor(for: status)
    }

    func statusTextColor(for status: ReviewStatus) -> Color {
        switch resolved {
        case .light:
            switch status {
            case .ready, .live:
                Color(red: 0x0F / 255.0, green: 0x8A / 255.0, blue: 0x44 / 255.0)
            case .inReview:
                Color(red: 0x9C / 255.0, green: 0x6F / 255.0, blue: 0x00 / 255.0)
            case .waiting:
                Color(red: 0x0A / 255.0, green: 0x76 / 255.0, blue: 0xC2 / 255.0)
            case .rejected:
                Color(red: 0xD6 / 255.0, green: 0x24 / 255.0, blue: 0x1D / 255.0)
            case .draft:
                Color(red: 0x5C / 255.0, green: 0x5C / 255.0, blue: 0x64 / 255.0)
            }
        case .dark, .glass:
            StatusColorPalette.ringColor(for: status)
        }
    }

    func pillStyle(for status: ReviewStatus) -> PillStyle {
        let accent = ringColor(for: status)
        let textColor = statusTextColor(for: status)
        switch resolved {
        case .light:
            return PillStyle(
                text: textColor,
                background: accent.opacity(0.14),
                border: accent.opacity(0.28)
            )
        case .dark:
            return PillStyle(
                text: textColor,
                background: accent.opacity(0.16),
                border: accent.opacity(0.30)
            )
        case .glass:
            return PillStyle(
                text: textColor,
                background: accent.opacity(0.24),
                border: accent.opacity(0.40)
            )
        }
    }
}
