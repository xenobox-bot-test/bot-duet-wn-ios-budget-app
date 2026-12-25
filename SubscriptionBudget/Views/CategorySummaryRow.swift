import SwiftUI

struct CategorySummaryRow: View {
    @Environment(\.locale) private var locale
    let summary: CategorySummary

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(summary.category.displayName)
                if let level = summary.budget?.level, let title = level.badgeTitle {
                    Text(title)
                        .font(.caption.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .foregroundStyle(.white)
                        .background(level.tint, in: .capsule)
                }
                Spacer()
                Text(summary.totals.formattedList(locale: locale))
            }
            if let budget = summary.budget {
                ProgressView(value: min(budget.fractionUsed, 1))
                    .tint(budget.level.tint)
                Text(detail(budget))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !budget.untracked.isEmpty {
                    Text("예산에 넣지 않은 다른 통화: \(budget.untracked.formattedList(locale: locale))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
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
    var badgeTitle: String? {
        switch self {
        case .within: nil
        case .near: "한도 임박"
        case .exceeded: "초과"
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
