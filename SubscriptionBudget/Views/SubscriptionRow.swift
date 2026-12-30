import SwiftUI

struct SubscriptionRow: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @AppStorage(WonRates.key) private var rates = WonRates()
    let subscription: RecurringSubscription
    let renewalDate: Date
    let today: Date
    var showsYearlyCost = false

    var body: some View {
        SubscriptionRowContent(
            name: subscription.name,
            category: subscription.category,
            date: renewalDate,
            distance: distance,
            amount: money?.formatted(locale: locale) ?? "금액 확인 필요",
            won: money.flatMap(rates.won)?.formatted(locale: locale),
            status: subscription.isActive ? cycle + firstPayment + yearlyCost : ending ?? "중지됨" + saved,
            note: subscription.note
        )
        .contentShape(Rectangle())
    }

    private var money: Money? {
        try? subscription.charge().money
    }

    private var distance: DayDistance? {
        guard subscription.isActive else { return nil }
        return DayDistance(from: today, to: renewalDate, calendar: calendar)
    }

    private var firstPayment: String {
        let start = subscription.startDate(in: calendar)
        return DayDistance(from: today, to: start, calendar: calendar).days > 0 ? ", 첫 결제 전" : ""
    }

    private var yearlyCost: String {
        guard showsYearlyCost, let cost = try? subscription.charge().yearlyCost() else { return "" }
        return ", 1년 \(cost.formatted(locale: locale))"
    }

    private var ending: String? {
        guard
            let lastDay = subscription.lastDay(in: calendar),
            DayDistance(from: today, to: lastDay, calendar: calendar).days > 0
        else { return nil }
        let day = lastDay.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month().day()
        )
        return "\(day)까지 써요"
    }

    private var saved: String {
        guard let money = subscription.savedByPausing(until: today, calendar: calendar) else { return "" }
        return ", \(money.formatted(locale: locale)) 아꼈어요"
    }

    private var cycle: String {
        BillingCycle(rawValue: subscription.billingCycleCode)?.displayName ?? "주기 확인 필요"
    }
}

struct SubscriptionRowContent: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let name: String
    let category: SpendingCategory
    let date: Date
    var distance: DayDistance?
    let amount: String
    var won: String?
    let status: String
    var note = ""

    var body: some View {
        AdaptiveRow {
            CategoryIcon(category: category)
            VStack(alignment: .leading) {
                Text(name)
                Text(dateText)
                    .font(.caption)
                    .foregroundStyle(Color.supporting)
                if !note.isEmpty {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(Color.supporting)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                }
            }
        } trailing: {
            VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing) {
                Text(amount)
                if let won {
                    Text("약 \(won)")
                        .font(.caption)
                        .foregroundStyle(Color.supporting)
                }
                Text(status)
                    .font(.caption)
                    .foregroundStyle(Color.supporting)
            }
        }
    }

    private var dateText: String {
        let day = date.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
                .year().month().day()
        )
        return distance.map { "\($0.displayText), \(day)" } ?? day
    }
}
