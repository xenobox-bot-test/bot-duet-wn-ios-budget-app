import SwiftUI

struct SubscriptionRow: View {
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let subscription: RecurringSubscription
    let renewalDate: Date

    var body: some View {
        AdaptiveRow {
            VStack(alignment: .leading) {
                Text(subscription.name)
                Text(renewalDate, format: .dateTime.year().month().day())
                    .font(.caption)
                    .foregroundStyle(Color.supporting)
            }
        } trailing: {
            VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing) {
                Text(amount)
                Text(subscription.isActive ? cycle : "중지됨")
                    .font(.caption)
                    .foregroundStyle(Color.supporting)
            }
        }
        .contentShape(Rectangle())
    }

    private var amount: String {
        (try? subscription.charge().money.formatted(locale: locale)) ?? "금액 확인 필요"
    }

    private var cycle: String {
        BillingCycle(rawValue: subscription.billingCycleCode)?.displayName ?? "주기 확인 필요"
    }
}
