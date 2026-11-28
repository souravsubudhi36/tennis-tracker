import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Colours and type shared by the iPhone app, the watch app and the share card.
/// Screens use these names instead of their own hex values.
enum Theme {
    /// Tennis-ball yellow. Reads well on dark backgrounds only (1.2:1 on white).
    static let ball = Color(hex: 0xDDF84A)

    /// Brand tint for controls and highlights: court green in light mode (6.5:1 on white),
    /// tennis-ball yellow in dark mode. The watch is always dark.
    static let tint: Color = {
        #if os(iOS)
        Color(UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: 0xDDF84A) : UIColor(hex: 0x2F6B12)
        })
        #else
        ball
        #endif
    }()

    /// Text drawn on top of `tint`, e.g. inside a prominent button.
    static let onTint: Color = {
        #if os(iOS)
        Color(UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: 0x14210A) : .white
        })
        #else
        Color(hex: 0x14210A)
        #endif
    }()

    static let heartRate = Color.red
    static let energy = Color.orange

    static func color(for kind: StrokeKind) -> Color {
        switch kind {
        case .forehand: tint
        case .backhand: .blue
        case .serve: .orange
        case .other: .gray
        }
    }

    /// Big athletic numbers: heavy, condensed, with digits that don't jump as they change.
    /// Scales with Dynamic Type.
    static func number(_ style: Font.TextStyle) -> Font {
        .system(style, weight: .heavy).width(.condensed).monospacedDigit()
    }

    /// Small all-caps labels above or below numbers.
    static func caption(_ style: Font.TextStyle = .caption) -> Font {
        .system(style, weight: .bold).width(.condensed)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

#if canImport(UIKit)
extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
#endif
