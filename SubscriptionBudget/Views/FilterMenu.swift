import SwiftUI

struct FilterMenu<Ordering: View>: View {
    @Binding var filter: RecordFilter
    var showsActivity = false
    var showsPeriod = false
    @ViewBuilder let ordering: Ordering

    var body: some View {
        Menu {
            ordering
            if showsPeriod {
                Picker("기간", selection: $filter.period) {
                    ForEach(RecordPeriod.allCases, id: \.self) { Text($0.displayName) }
                }
                .pickerStyle(.menu)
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
            if isFiltering {
                Button("조건 지우기", systemImage: "xmark.circle") {
                    filter = RecordFilter(query: filter.query)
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
        filter.category != nil || filter.activity != .all || filter.period != .all
    }
}
