import SwiftUI

extension Color {
    static let supporting = Color.primary.opacity(0.7)

    static let warning = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 1, green: 0.5, blue: 0.47, alpha: 1)
                : UIColor(red: 0.72, green: 0, blue: 0.05, alpha: 1)
        }
    )
}

struct BadgeColors {
    let text: Color
    let background: Color

    static let near = BadgeColors(text: .black, background: Color(red: 1, green: 0.62, blue: 0.04))
    static let exceeded = BadgeColors(text: .white, background: Color(red: 0.72, green: 0, blue: 0.05))
}
