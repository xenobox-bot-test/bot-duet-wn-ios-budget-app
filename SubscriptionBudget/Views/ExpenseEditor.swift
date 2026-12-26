import SwiftUI

struct ExpenseEditor: Identifiable {
    let id = UUID()
    let draft: ExpenseDraft
    var expense: Expense?
}

extension View {
    func expenseSheet(_ editor: Binding<ExpenseEditor?>) -> some View {
        sheet(item: editor) {
            ExpenseFormView(draft: $0.draft, expense: $0.expense)
        }
    }
}
