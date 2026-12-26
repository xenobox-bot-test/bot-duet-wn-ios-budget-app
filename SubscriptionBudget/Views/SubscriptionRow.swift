import SwiftUI

struct SubscriptionRow: View {
    @Environment(\.locale) private var locale
    let subscription: RecurringSubscription
    let renewalDate: Date
    var showsYearlyCost = false

    var body: some View {
        SubscriptionRowContent(
            name: subscription.name,
            date: renewalDate,
            amount: (try? subscription.charge().money.formatted(locale: locale)) ?? "금액 확인 필요",
            status: subscription.isActive ? cycle + yearlyCost : "중지됨"
        )
        .contentShape(Rectangle())
    }

    private var yearlyCost: String {
        guard showsYearlyCost, let cost = try? subscription.charge().yearlyCost() else { return "" }
        return ", 1년 \(cost.formatted(locale: locale))"
    }

    private var cycle: String {
        BillingCycle(rawValue: subscription.billingCycleCode)?.displayName ?? "주기 확인 필요"
    }
}

struct SubscriptionRowContent: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let name: String
    let date: Date
    let amount: String
    let status: String

    var body: some View {
        AdaptiveRow {
            VStack(alignment: .leading) {
                Text(name)
                Text(date, format: .dateTime.year().month().day())
                    .font(.caption)
                    .foregroundStyle(Color.supporting)
            }
        } trailing: {
            VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing) {
                Text(amount)
                Text(status)
                    .font(.caption)
                    .foregroundStyle(Color.supporting)
            }
        }
    }
}
