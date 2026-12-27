import SwiftUI

struct CategoryIcon: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let category: SpendingCategory

    var body: some View {
        if !dynamicTypeSize.isAccessibilitySize {
            Image(systemName: category.symbolName)
                .foregroundStyle(Color.supporting)
                .frame(width: 28)
                .accessibilityHidden(true)
        }
    }
}

extension SpendingCategory {
    var symbolName: String {
        switch self {
        case .food: "fork.knife"
        case .housing: "house"
        case .transport: "tram"
        case .entertainment: "popcorn"
        case .productivity: "briefcase"
        case .health: "cross.case"
        case .other: "square.grid.2x2"
        }
    }
}
