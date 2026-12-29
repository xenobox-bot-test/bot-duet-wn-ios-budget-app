import SwiftData
import SwiftUI

struct PossibleSavingsView: View {
    @Environment(\.locale) private var locale
    @Query private var subscriptions: [RecurringSubscription]
    @State private var chosen: Set<UUID> = []

    var body: some View {
        List {
            Section {
                switch savings {
                case .success(let savings?):
                    Text("한 달에 \(savings.monthly.formattedList(locale: locale)) 아껴요")
                        .font(.headline)
                    Text("1년이면 \(savings.yearly.formattedList(locale: locale)) 아껴요")
                case .success(nil):
                    Text("끊을까 하는 구독을 골라 보세요")
                        .foregroundStyle(Color.supporting)
                case .failure:
                    Text("합계를 계산할 수 없어요")
                        .foregroundStyle(Color.warning)
                }
            }
            Section {
                ForEach(active) { subscription in
                    Button {
                        chosen.formSymmetricDifference([subscription.id])
                    } label: {
                        row(subscription)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isChosen(subscription) ? .isSelected : [])
                }
            } footer: {
                Text("여기서 골라도 구독은 그대로 있어요.")
                    .foregroundStyle(Color.supporting)
            }
        }
        .navigationTitle("아낄 돈 보기")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var active: [RecurringSubscription] {
        RecurringSubscription.mostExpensiveFirst(subscriptions.filter(\.isActive))
    }

    private var savings: Result<PossibleSavings?, Error> {
        Result { try PossibleSavings(charges: active.filter(isChosen).map { try $0.charge() }) }
    }

    private func isChosen(_ subscription: RecurringSubscription) -> Bool {
        chosen.contains(subscription.id)
    }

    private func row(_ subscription: RecurringSubscription) -> some View {
        AdaptiveRow {
            Image(systemName: isChosen(subscription) ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(isChosen(subscription) ? Color.accentColor : Color.supporting)
                .accessibilityHidden(true)
            Text(subscription.name)
        } trailing: {
            Text("1년 \(yearlyCost(of: subscription))")
                .foregroundStyle(Color.supporting)
        }
        .contentShape(Rectangle())
    }

    private func yearlyCost(of subscription: RecurringSubscription) -> String {
        (try? subscription.charge().yearlyCost().formatted(locale: locale)) ?? "금액 확인 필요"
    }
}
