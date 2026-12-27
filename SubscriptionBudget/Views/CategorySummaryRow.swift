import SwiftUI

struct CategorySummaryRow: View {
    let summary: CategorySummary

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            AdaptiveRow {
                HStack {
                    CategoryIcon(category: summary.category)
                    Text(summary.category.displayName)
                    if let level = summary.budget?.level, let badge = level.badge {
                        Text(badge.title)
                            .font(.caption.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .foregroundStyle(badge.colors.text)
                            .background(badge.colors.background, in: .capsule)
                    }
                }
            } trailing: {
                AmountsText(amounts: summary.totals)
            }
            if !summary.shares.isEmpty {
                Text(summary.shares.map(\.displayText).joined(separator: ", "))
                    .font(.caption)
                    .foregroundStyle(Color.supporting)
            }
            if let budget = summary.budget {
                BudgetProgress(budget: budget)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private extension BudgetLevel {
    var badge: (title: String, colors: BadgeColors)? {
        switch self {
        case .within: nil
        case .near: ("한도 임박", .near)
        case .exceeded: ("초과", .exceeded)
        }
    }
}
