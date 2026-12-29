import AppIntents
import Foundation
import SwiftData

struct CheckPaymentsIntent: AppIntent {
    static let title: LocalizedStringResource = "낼 구독료 확인"
    static let description: IntentDescription? = IntentDescription("앱을 열지 않고 7일 안에 낼 구독료를 알려 줘요.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    private static let listedCount = 3

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let answer = try self.answer(from: AppStore.shared.get().mainContext)
        return .result(dialog: "\(answer)")
    }

    @MainActor
    func answer(
        from context: ModelContext,
        at date: Date = .now,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) throws -> String {
        let subscriptions = try context.fetch(FetchDescriptor<RecurringSubscription>())
            .filter(\.hasPayments)
            .map { try $0.planned(in: calendar) }
        let upcoming = UpcomingPayments(subscriptions: subscriptions, from: date, calendar: calendar)
        let lines = upcoming.payments.prefix(Self.listedCount).map { payment in
            let distance = DayDistance(from: date, to: payment.date, calendar: calendar)
            return "\(distance.displayText) \(payment.name) \(payment.money.formatted(locale: locale))"
        }
        guard let first = lines.first else {
            return "\(UpcomingPayments.dayCount)일 안에 낼 구독료가 없어요."
        }
        let count = upcoming.payments.count
        guard count > 1 else { return "\(first) 나가요." }
        let total = try upcoming.totalsByCurrency().formattedList(locale: locale)
        var sentences = [
            "\(UpcomingPayments.dayCount)일 안에 구독료 \(count)건, 모두 \(total) 나가요.",
            "\(lines.joined(separator: ", "))."
        ]
        if count > lines.count {
            sentences.append("그 밖에 \(count - lines.count)건이 더 있어요.")
        }
        return sentences.joined(separator: " ")
    }
}
