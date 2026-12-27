import SwiftUI

struct SubscriptionEditor: Identifiable {
    let draft: SubscriptionDraft
    let subscription: RecurringSubscription

    var id: UUID { subscription.id }

    init?(
        paying payment: PlannedPayment,
        among subscriptions: [RecurringSubscription],
        calendar: Calendar,
        locale: Locale
    ) {
        guard
            let subscription = subscriptions.first(where: { $0.id == payment.id }),
            let draft = try? SubscriptionDraft(
                subscription: subscription,
                calendar: calendar,
                locale: locale
            )
        else { return nil }
        self.draft = draft
        self.subscription = subscription
    }
}

struct OpensSubscriptionStyle: ViewModifier {
    let open: () -> Void

    func body(content: Content) -> some View {
        Button(action: open) {
            content.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("구독을 고치거나 중지할 수 있어요")
    }
}

extension View {
    func opensSubscription(_ open: @escaping () -> Void) -> some View {
        modifier(OpensSubscriptionStyle(open: open))
    }

    func subscriptionSheet(_ editor: Binding<SubscriptionEditor?>) -> some View {
        sheet(item: editor) {
            SubscriptionFormView(draft: $0.draft, subscription: $0.subscription)
        }
    }
}
