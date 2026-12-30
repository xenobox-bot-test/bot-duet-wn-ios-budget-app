import SwiftUI

struct MonthWidgetView: View {
    let state: WidgetState
    let isWide: Bool

    var body: some View {
        switch state {
        case .empty:
            message("앱을 열면 이번 달 합계가 보여요")
        case .hidden:
            message("앱 잠금을 켜서 금액을 숨겼어요")
        case .shown(let total, let budget, let payments):
            if isWide {
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        month(total: total, budget: budget)
                        if let link = WidgetLink.addExpense {
                            Link(destination: link) {
                                Label("지출 추가", systemImage: "plus.circle.fill")
                                    .font(.footnote.bold())
                                    .frame(minHeight: 44)
                            }
                        }
                    }
                    upcoming(payments, limit: 3)
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    month(total: total, budget: budget)
                    upcoming(payments, limit: 1)
                }
            }
        }
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func month(total: String?, budget: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("이번 달 합계")
                .font(.caption)
                .foregroundStyle(.secondary)
            if let total {
                Text(total)
                    .font(.title3.bold())
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .privacySensitive()
            } else {
                Text("앱을 열면 새로 보여요")
                    .font(.footnote)
            }
            if let budget {
                Text(budget)
                    .font(.caption)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                    .privacySensitive()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func upcoming(_ payments: [WidgetState.Upcoming], limit: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if payments.isEmpty {
                Text("곧 낼 결제가 없어요")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(payments.prefix(limit).enumerated()), id: \.offset) { _, payment in
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(payment.distance) \(payment.name)")
                        .font(.caption)
                        .lineLimit(1)
                    Text(payment.amount)
                        .font(.caption.bold())
                        .minimumScaleFactor(0.7)
                        .lineLimit(1)
                }
                .privacySensitive()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
