import SwiftUI

struct MonthlyIncomeSection: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @AppStorage(MonthlyIncome.key) private var income = MonthlyIncome()
    @State private var text: String?

    var body: some View {
        Section {
            TextField("한 달 수입", text: amount)
                .keyboardType(.numberPad)
                .accessibilityLabel("한 달 수입")
        } header: {
            Text("한 달 수입 (원)")
                .foregroundStyle(Color.supporting)
        } footer: {
            Text("요약에 남은 돈이 나와요. 바꾸면 이번 달부터 적용해요.")
                .foregroundStyle(Color.supporting)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var amount: Binding<String> {
        Binding {
            text ?? income.money(inMonthOf: .now, calendar: calendar)
                .map { AmountParser.editableText(for: $0, locale: locale) } ?? ""
        } set: {
            text = $0
            income.set($0, fromMonthOf: .now, calendar: calendar, locale: locale)
        }
    }
}

struct SavingGoalSection: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @AppStorage(MonthlyIncome.savingGoalKey) private var goal = MonthlyIncome()
    @State private var text: String?

    var body: some View {
        Section {
            TextField("한 달 저축 목표", text: amount)
                .keyboardType(.numberPad)
                .accessibilityLabel("한 달 저축 목표")
        } header: {
            Text("한 달 저축 목표 (원)")
                .foregroundStyle(Color.supporting)
        }
    }

    private var amount: Binding<String> {
        Binding {
            text ?? goal.savingGoal(inMonthOf: .now, calendar: calendar)
                .map { AmountParser.editableText(for: $0, locale: locale) } ?? ""
        } set: {
            text = $0
            goal.set($0, fromMonthOf: .now, calendar: calendar, locale: locale)
        }
    }
}

struct IncomeShareRow: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @AppStorage(MonthlyIncome.key) private var income = MonthlyIncome()
    @AppStorage(WonRates.key) private var rates = WonRates()
    let monthlyCosts: [Money]

    var body: some View {
        if let share = IncomeShare(
            cost: rates.total(of: monthlyCosts),
            income: income.money(inMonthOf: .now, calendar: calendar)
        ) {
            LabeledContent("수입에서 차지하는 비율", value: share.formatted(locale: locale))
                .foregroundStyle(Color.supporting)
        }
    }
}

struct IncomeBalanceRow: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @AppStorage(MonthlyIncome.key) private var income = MonthlyIncome()
    @AppStorage(MonthlyIncome.savingGoalKey) private var goal = MonthlyIncome()
    @AppStorage(WonRates.key) private var rates = WonRates()
    let totals: [Money]
    let month: Date

    var body: some View {
        if let balance {
            let amount = balance.difference.formatted(locale: locale)
            if balance.isOverspent {
                LabeledContent("수입보다 더 쓴 돈", value: amount)
                    .foregroundStyle(Color.warning)
            } else {
                LabeledContent("수입에서 남은 돈", value: "\(amount) (\(balance.savedPercent)%)")
            }
            if let progress = SavingProgress(
                balance: balance, goal: goal.savingGoal(inMonthOf: month, calendar: calendar)
            ) {
                let difference = progress.difference.formatted(locale: locale)
                Text(progress.isReached ? "저축 목표를 빼고 \(difference) 남아요" : "저축 목표까지 \(difference) 모자라요")
                    .font(.subheadline)
                    .foregroundStyle(progress.isReached ? Color.supporting : Color.warning)
            }
        }
    }

    private var balance: IncomeBalance? {
        IncomeBalance(
            income: income.money(inMonthOf: month, calendar: calendar),
            spent: rates.total(of: totals)
        )
    }
}
