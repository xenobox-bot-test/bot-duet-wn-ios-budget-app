import SwiftUI

enum Appearance: String, CaseIterable, Sendable {
    case system
    case light
    case dark

    static let key = "appearance"

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    var displayName: String {
        switch self {
        case .system: "기기 설정대로"
        case .light: "밝게"
        case .dark: "어둡게"
        }
    }
}

struct ChosenAppearance: ViewModifier {
    @AppStorage(Appearance.key) private var appearance = Appearance.system

    func body(content: Content) -> some View {
        content.preferredColorScheme(colorScheme)
    }

    private var colorScheme: ColorScheme? {
        #if DEBUG
        return UITestSeed.colorScheme ?? appearance.colorScheme
        #else
        return appearance.colorScheme
        #endif
    }
}

struct AppearancePicker: View {
    @AppStorage(Appearance.key) private var appearance = Appearance.system

    var body: some View {
        Picker("화면 모드", selection: $appearance) {
            ForEach(Appearance.allCases, id: \.self) { Text($0.displayName) }
        }
    }
}
