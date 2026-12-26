import SwiftUI

struct FilterMenu: View {
    @Binding var filter: RecordFilter
    var order: Binding<ExpenseOrder>?
    var showsActivity = false

    var body: some View {
        Menu {
            if let order {
                Picker("순서", selection: order) {
                    ForEach(ExpenseOrder.allCases, id: \.self) { Text($0.displayName) }
                }
            }
            Picker("분류", selection: $filter.category) {
                Text("모든 분류").tag(SpendingCategory?.none)
                ForEach(SpendingCategory.allCases, id: \.self) { category in
                    Text(category.displayName).tag(SpendingCategory?.some(category))
                }
            }
            if showsActivity {
                Picker("상태", selection: $filter.activity) {
                    ForEach(ActivityFilter.allCases, id: \.self) { Text($0.displayName) }
                }
            }
        } label: {
            Label(
                "필터",
                systemImage: isFiltering
                    ? "line.3.horizontal.decrease.circle.fill"
                    : "line.3.horizontal.decrease.circle"
            )
        }
    }

    private var isFiltering: Bool {
        filter.category != nil || filter.activity != .all
    }
}
