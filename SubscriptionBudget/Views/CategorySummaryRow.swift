import SwiftUI

struct CategorySummaryRow: View {
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let summary: CategorySummary

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            AdaptiveRow {
                HStack {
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
                totals
            }
            if let budget = summary.budget {
                ProgressView(value: min(budget.fractionUsed, 1))
                    .tint(budget.level.tint)
                Text(detail(budget))
                    .font(.caption)
                    .foregroundStyle(Color.supporting)
                if !budget.untracked.isEmpty {
                    Text("예산에 넣지 않은 다른 통화: \(budget.untracked.formattedList(locale: locale))")
                        .font(.caption)
                        .foregroundStyle(Color.supporting)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var totals: some View {
        if dynamicTypeSize.isAccessibilitySize, !summary.totals.isEmpty {
            ForEach(summary.totals, id: \.currency) { money in
                Text(money.formatted(locale: locale))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
        } else {
            Text(summary.totals.formattedList(locale: locale))
        }
    }

    private func detail(_ budget: BudgetStatus) -> String {
        let limit = budget.limit.formatted(locale: locale)
        let difference = budget.difference.formatted(locale: locale)
        return budget.level == .exceeded
            ? "한도 \(limit), \(difference) 초과"
            : "한도 \(limit), \(difference) 남음"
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

    var tint: Color {
        switch self {
        case .within: .green
        case .near: .orange
        case .exceeded: .red
        }
    }
}
