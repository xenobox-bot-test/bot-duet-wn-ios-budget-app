import SwiftUI

struct SummaryRowsView: View {
    @AppStorage(HiddenSummaryRows.key) private var hiddenRows = HiddenSummaryRows()

    var body: some View {
        Form {
            Section {
                ForEach(SummaryRow.allCases) { row in
                    Toggle(name(of: row), isOn: isShown(row))
                }
            } header: {
                Text("끈 항목은 요약에서만 숨겨요. 기록은 그대로 있어요.")
                    .foregroundStyle(Color.supporting)
            }
        }
        .navigationTitle("요약 항목")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func isShown(_ row: SummaryRow) -> Binding<Bool> {
        Binding {
            hiddenRows.shows(row)
        } set: {
            hiddenRows.set(row, isShown: $0)
        }
    }

    private func name(of row: SummaryRow) -> String {
        switch row {
        case .upcomingPayments: "7일 안의 결제"
        case .monthComparison: "지난달과 비교"
        case .spentToday: "오늘 쓴 돈"
        case .spentThisWeek: "이번 주 쓴 돈"
        case .noSpendDays: "무지출"
        case .forecast: "월말 예상"
        case .largestExpenses: "가장 큰 지출"
        }
    }
}
