import SwiftData
import SwiftUI

struct HomeView: View {
    @Query(
        filter: #Predicate<RecurringSubscription> { $0.isActive },
        sort: \RecurringSubscription.nextRenewalAt
    )
    private var subscriptions: [RecurringSubscription]

    var body: some View {
        NavigationStack {
            List {
                Section("월 고정 지출") {
                    monthlyTotals
                }
                Section("구독") {
                    if subscriptions.isEmpty {
                        Text("등록된 구독이 없어요")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(subscriptions) { subscription in
                        LabeledContent(subscription.name) {
                            Text(subscription.nextRenewalAt, format: .dateTime.month().day())
                        }
                    }
                }
            }
            .navigationTitle("구독 가계부")
        }
    }

    @ViewBuilder
    private var monthlyTotals: some View {
        switch totals {
        case .success(let amounts) where amounts.isEmpty:
            Text(Money.zero(.krw).formatted())
        case .success(let amounts):
            ForEach(amounts, id: \.currency) { money in
                Text(money.formatted())
            }
        case .failure:
            Text("합계를 계산할 수 없어요")
                .foregroundStyle(.red)
        }
    }

    private var totals: Result<[Money], Error> {
        Result {
            let charges = try subscriptions.map { try $0.charge() }
            return try SpendingCalculator.monthlyFixedTotalsByCurrency(of: charges)
        }
    }
}
