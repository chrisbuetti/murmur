import SwiftUI

// Murmur design system. Central tokens for color, type, spacing, and shape so the
// whole app shares one visual language. Derived from the Murmur redesign spec:
// a quiet, dusty indigo palette on soft neutrals, with SF rounded type and gentle
// glassy surfaces. Everything adapts to light and dark mode.

enum Theme {

    // MARK: Palette

    enum Palette {
        // Indigo accent, tuned to the warm paper redesign.
        static let indigo = Color(hex: 0x5C57A6)
        static let indigoDeep = Color(hex: 0x423E85)
        static let indigoSoft = Color(hex: 0xC4C1DC)
        static let indigoTint = Color(hex: 0xE4E2EE)

        // Ink (text) ramp, warm near black.
        static let ink = Color(hex: 0x23211E)
        static let inkSoft = Color(hex: 0x3B3833)
        static let inkMuted = Color(hex: 0x7C776F)
        static let inkFaint = Color(hex: 0x9A948B)

        // Warm paper neutrals for surfaces and hairlines.
        static let surface = Color(hex: 0xFBFAF8)      // content background
        static let surfaceRaised = Color(hex: 0xFAF9F6) // cards
        static let sidebar = Color(hex: 0xF7F6F3)       // sidebar background
        static let windowTint = Color(hex: 0xE8E5DF)    // outer window tint
        static let card = Color(hex: 0xF1EFEB)
        static let selectedPill = Color(hex: 0xE7E3DC)  // selected sidebar row
        static let hairline = Color(hex: 0xDCD8D1)
        static let hairlineSoft = Color(hex: 0xEAE7E0)

        // Semantic.
        static let success = Color(hex: 0x3E9E55)
        static let successTint = Color(hex: 0xD3E5D8)
        static let warning = Color(hex: 0xF0655A)
        static let warningTint = Color(hex: 0xF7E7E4)

        // Dark mode surfaces.
        static let darkBase = Color(hex: 0x1B1C22)
        static let darkCard = Color(hex: 0x24262E)
        static let darkRaised = Color(hex: 0x2E2F38)
        static let darkHairline = Color(hex: 0x3B3C46)
    }

    // MARK: Gradients

    /// The signature icon and HUD gradient: soft indigo, top left to bottom right.
    static var indigoGradient: LinearGradient {
        LinearGradient(
            colors: [Color(hex: 0x8A8DE0), Color(hex: 0x6265A8)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    /// Glassy HUD backdrop gradient (dusk indigo to slate).
    static var hudGradient: LinearGradient {
        LinearGradient(
            colors: [Color(hex: 0x6E6F9E), Color(hex: 0x4C4E66)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    // MARK: Typography

    enum Font {
        static func display(_ size: CGFloat) -> SwiftUI.Font {
            .system(size: size, weight: .semibold, design: .rounded)
        }
        static func title(_ size: CGFloat = 20) -> SwiftUI.Font {
            .system(size: size, weight: .semibold, design: .rounded)
        }
        static func body(_ size: CGFloat = 13) -> SwiftUI.Font {
            .system(size: size, weight: .regular, design: .rounded)
        }
        static func label(_ size: CGFloat = 12) -> SwiftUI.Font {
            .system(size: size, weight: .medium, design: .rounded)
        }
        static func mono(_ size: CGFloat = 11) -> SwiftUI.Font {
            .system(size: size, weight: .medium, design: .monospaced)
        }
    }

    // MARK: Spacing and shape

    enum Space {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
    }

    enum Radius {
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let pill: CGFloat = 999
    }
}

// MARK: Color hex helper

extension Color {
    init(hex: UInt, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}
