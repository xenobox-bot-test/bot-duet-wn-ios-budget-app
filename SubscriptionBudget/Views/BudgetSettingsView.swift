import SwiftData
import SwiftUI

struct BudgetSettingsView: View {
    @Environment(\.locale) private var locale
    @Query private var budgets: [CategoryBudget]
    @State private var editedScope: BudgetScope?
    @State private var isSuggesting = false

    var body: some View {
        List {
            MonthlyIncomeSection()
            SavingGoalSection()
            Section {
                row(.total)
                if let plan {
                    planRows(plan)
                }
                if !budgets.isEmpty {
                    NavigationLink("지난달까지 예산을 지켰는지 보기") {
                        BudgetHistoryView(today: .now)
                    }
                }
            } header: {
                Text("한 달 전체")
                    .foregroundStyle(Color.supporting)
            }
            Section {
                ForEach(SpendingCategory.allCases, id: \.self) { row(.category($0)) }
                if SpendingCategory.allCases.contains(where: { limit(.category($0)) == nil }) {
                    Button("쓴 돈에 맞춰 한도 정하기") { isSuggesting = true }
                }
            } header: {
                Text("카테고리")
                    .foregroundStyle(Color.supporting)
            }
        }
        .navigationTitle("월 예산")
        .sheet(isPresented: $isSuggesting) { LimitSuggestionsView() }
        .sheet(item: $editedScope) { scope in
            BudgetFormView(scope: scope, limit: limit(scope), locale: locale)
        }
    }

    @ViewBuilder
    private func planRows(_ plan: BudgetPlan) -> some View {
        LabeledContent("카테고리 합계", value: plan.categoryTotals.formattedList(locale: locale))
        switch plan.balance {
        case .unassigned(let money):
            LabeledContent("나누지 않은 돈", value: money.formatted(locale: locale))
        case .exceeded(let money):
            WarningRow(text: "카테고리 합계가 전체보다 \(money.formatted(locale: locale)) 많아요")
        case nil:
            EmptyView()
        }
    }

    private var plan: BudgetPlan? {
        BudgetPlan(
            total: limit(.total),
            categories: SpendingCategory.allCases.compactMap { limit(.category($0)) }
        )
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
