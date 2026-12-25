import SwiftUI

struct SubscriptionRow: View {
    @Environment(\.locale) private var locale
    let subscription: RecurringSubscription
    let renewalDate: Date

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(subscription.name)
                Text(renewalDate, format: .dateTime.year().month().day())
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing) {
                Text(amount)
                Text(subscription.isActive ? cycle : "중지됨")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
        .opacity(subscription.isActive ? 1 : 0.5)
    }

    private var amount: String {
        (try? subscription.charge().money.formatted(locale: locale)) ?? "금액 확인 필요"
    }

    private var cycle: String {
        BillingCycle(rawValue: subscription.billingCycleCode)?.displayName ?? "주기 확인 필요"
    }
}
