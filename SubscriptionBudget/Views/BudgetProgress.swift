import SwiftUI

struct BudgetProgress: View {
    @Environment(\.locale) private var locale
    let budget: BudgetStatus

    var body: some View {
        ProgressView(value: min(budget.fractionUsed, 1))
            .tint(tint)
        Text(detail)
            .font(.caption)
            .foregroundStyle(Color.supporting)
        if !budget.untracked.isEmpty {
            Text("예산에 넣지 않은 다른 통화: \(budget.untracked.formattedList(locale: locale))")
                .font(.caption)
                .foregroundStyle(Color.supporting)
        }
    }

    private var detail: String {
        let limit = budget.limit.formatted(locale: locale)
        let difference = budget.difference.formatted(locale: locale)
        return budget.level == .exceeded
            ? "한도 \(limit), \(difference) 초과"
            : "한도 \(limit), \(difference) 남음"
    }

    private var tint: Color {
        switch budget.level {
        case .within: .green
        case .near: .orange
        case .exceeded: .red
        }
    }
}
