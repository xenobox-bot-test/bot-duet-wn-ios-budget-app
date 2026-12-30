import SwiftUI

struct FilterMenu<Ordering: View>: View {
    @Binding var filter: RecordFilter
    var showsActivity = false
    var showsPeriod = false
    var showsReceipt = false
    var tags: [String] = []
    var chooseDays: (() -> Void)?
    @ViewBuilder let ordering: Ordering

    var body: some View {
        Menu {
            if isFiltering {
                Button("조건 지우기", systemImage: "xmark.circle") {
                    filter = RecordFilter(query: filter.query)
                }
            }
            ordering
            if showsPeriod {
                Picker("기간", selection: $filter.period) {
                    ForEach(RecordPeriod.allCases, id: \.self) { Text($0.displayName) }
                }
                .pickerStyle(.menu)
            }
            if let chooseDays {
                Button("날짜로 찾기", systemImage: "calendar", action: chooseDays)
            }
            if showsReceipt {
                Toggle("영수증 있는 것만", systemImage: "paperclip", isOn: $filter.hasReceipt)
            }
            Picker("분류", selection: $filter.category) {
                Text("모든 분류").tag(SpendingCategory?.none)
                ForEach(SpendingCategory.allCases, id: \.self) { category in
                    Text(category.displayName).tag(SpendingCategory?.some(category))
                }
            }
            if !tags.isEmpty {
                Picker("태그", selection: $filter.tag) {
                    Text("모든 태그").tag(String?.none)
                    ForEach(tags, id: \.self) { Text($0).tag(String?.some($0)) }
                }
                .pickerStyle(.menu)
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
        filter.category != nil || filter.activity != .all || filter.period != .all
            || filter.tag != nil || filter.days != nil || filter.hasReceipt
    }
}
