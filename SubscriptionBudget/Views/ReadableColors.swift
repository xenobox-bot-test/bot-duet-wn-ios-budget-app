import SwiftUI

extension Color {
    static let supporting = Color.primary.opacity(0.7)

    static let warning = adaptive(light: (0.72, 0, 0.05), dark: (1, 0.5, 0.47))
    static let chosen = adaptive(light: (0.8, 0.89, 1), dark: (0.1, 0.24, 0.42))
    static let chosenEdge = adaptive(light: (0, 0.3, 0.75), dark: (0.55, 0.78, 1))
    static let expenseSeries = adaptive(light: (0.145, 0.49, 0.878), dark: (0.2, 0.549, 0.929))
    static let subscriptionSeries = adaptive(light: (0.867, 0.353, 0.078), dark: (0.906, 0.4, 0.141))

    private static func adaptive(
        light: (red: Double, green: Double, blue: Double),
        dark: (red: Double, green: Double, blue: Double)
    ) -> Color {
        Color(
            uiColor: UIColor { traits in
                let color = traits.userInterfaceStyle == .dark ? dark : light
                return UIColor(red: color.red, green: color.green, blue: color.blue, alpha: 1)
            }
        )
    }
}

struct BadgeColors {
    let text: Color
    let background: Color

    static let near = BadgeColors(text: .black, background: Color(red: 1, green: 0.62, blue: 0.04))
    static let exceeded = BadgeColors(text: .white, background: Color(red: 0.72, green: 0, blue: 0.05))
}
