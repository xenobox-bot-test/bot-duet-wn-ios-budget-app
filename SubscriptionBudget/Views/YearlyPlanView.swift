import SwiftUI

struct YearlyPlanView: View {
    @Environment(\.locale) private var locale
    @State private var priceText = ""

    let charge: RecurringCharge

    var body: some View {
        Form {
            Section {
                TextField("1년 요금", text: $priceText)
                    .keyboardType(charge.money.currency.fractionDigits == 0 ? .numberPad : .decimalPad)
            } footer: {
                Text("한 해치를 한 번에 낼 때의 금액을 \(charge.money.currency.rawValue)로 적어 보세요. 구독 내용은 바뀌지 않아요.")
                    .foregroundStyle(Color.supporting)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let plan {
                Section {
                    Text(plan.headline(locale: locale))
                        .font(.headline)
                    LabeledContent("지금처럼 1년", value: plan.currentCost.formatted(locale: locale))
                    LabeledContent("1년 요금제의 한 달 값", value: plan.monthlyShare.formatted(locale: locale))
                    if let months = plan.cheaperAfterMonths {
                        Text("\(months)달 넘게 쓰면 1년 요금제가 더 싸요")
                    }
                }
            }
        }
        .navigationTitle("1년 요금제 비교")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var plan: YearlyPlan? {
        AmountParser.parse(priceText, currency: charge.money.currency, locale: locale)
            .flatMap { YearlyPlan(price: $0, insteadOf: charge) }
    }
}
