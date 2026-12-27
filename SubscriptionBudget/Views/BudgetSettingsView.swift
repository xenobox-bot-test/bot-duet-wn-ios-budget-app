import SwiftData
import SwiftUI

struct BudgetSettingsView: View {
    @Environment(\.locale) private var locale
    @Query private var budgets: [CategoryBudget]
    @State private var editedScope: BudgetScope?

    var body: some View {
        List {
            MonthlyIncomeSection()
            Section {
                row(.total)
            } header: {
                Text("한 달 전체")
                    .foregroundStyle(Color.supporting)
            }
            Section {
                ForEach(SpendingCategory.allCases, id: \.self) { row(.category($0)) }
            } header: {
                Text("카테고리")
                    .foregroundStyle(Color.supporting)
            }
        }
        .navigationTitle("월 예산")
        .sheet(item: $editedScope) { scope in
            BudgetFormView(scope: scope, limit: limit(scope), locale: locale)
        }
    }

    private func row(_ scope: BudgetScope) -> some View {
        Button {
            editedScope = scope
        } label: {
            LabeledContent(scope.displayName, value: limitText(scope))
        }
    }

    private func limit(_ scope: BudgetScope) -> Money? {
        budgets
            .first { $0.categoryCode == scope.code }
            .flatMap { try? $0.limit()?.limit }
    }

    private func limitText(_ scope: BudgetScope) -> String {
        limit(scope)?.formatted(locale: locale) ?? "없음"
    }
}

extension SpendingCategory: Identifiable {
    var id: Self { self }
}

extension BudgetScope: Identifiable {
    var id: Self { self }
}
