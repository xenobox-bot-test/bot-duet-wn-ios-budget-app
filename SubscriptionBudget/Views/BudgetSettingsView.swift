import SwiftData
import SwiftUI

struct BudgetSettingsView: View {
    @Environment(\.locale) private var locale
    @Query private var budgets: [CategoryBudget]
    @State private var editedCategory: SpendingCategory?

    var body: some View {
        List(SpendingCategory.allCases, id: \.self) { category in
            Button {
                editedCategory = category
            } label: {
                LabeledContent(category.displayName, value: limitText(category))
            }
        }
        .navigationTitle("카테고리 예산")
        .sheet(item: $editedCategory) { category in
            BudgetFormView(category: category, limit: limit(category), locale: locale)
        }
    }

    private func limit(_ category: SpendingCategory) -> Money? {
        budgets
            .first { $0.categoryCode == category.rawValue }
            .flatMap { try? $0.limit()?.limit }
    }

    private func limitText(_ category: SpendingCategory) -> String {
        limit(category)?.formatted(locale: locale) ?? "없음"
    }
}

extension SpendingCategory: Identifiable {
    var id: Self { self }
}
