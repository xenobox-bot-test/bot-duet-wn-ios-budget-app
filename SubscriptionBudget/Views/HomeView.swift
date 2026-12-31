import SwiftData
import SwiftUI

struct HomeView: View {
    private enum Editor: Identifiable {
        case add(SubscriptionDraft)
        case edit(SubscriptionDraft, RecurringSubscription)

        var id: UUID? {
            switch self {
            case .add: nil
            case .edit(_, let subscription): subscription.id
            }
        }
    }

    private struct Renewal: Identifiable {
        let subscription: RecurringSubscription
        let date: Date

        var id: UUID { subscription.id }
    }

    private struct Deletion {
        let subscription: RecurringSubscription
        let name: String
        let canPause: Bool
        let message: String

        init(_ subscription: RecurringSubscription) {
            self.subscription = subscription
            name = subscription.name
            canPause = subscription.isActive
            if subscription.isActive {
                message = "지난 결제도 모든 달의 합계에서 사라져요. 중지를 고르면 오늘까지의 결제는 남아요."
            } else if subscription.hasPayments {
                message = "지난 결제도 모든 달의 합계에서 사라져요. 이미 중지한 구독이라 그대로 두면 지난 결제가 남아요."
            } else {
                message = "합계에 들어간 결제가 없어서 모든 달의 합계는 그대로예요."
            }
        }
    }

    @Environment(\.modelContext) private var modelContext
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Query private var subscriptions: [RecurringSubscription]
    @State private var filter = RecordFilter()
    @AppStorage("subscriptionOrder") private var order = SubscriptionOrder.nextPayment
    @State private var editor: Editor?
    @State private var deletion: Deletion?
    @State private var deleted: DeletedSubscription?
    @State private var isChoosingFile = false
    @State private var preview: ImportPreview<SubscriptionRecord>?
    @State private var errorMessage: String?
    @State private var monthlyExpenses: [MonthlyExpense] = []

    let today: Date

    var body: some View {
        NavigationStack {
            List {
                Section("월 고정 지출") {
                    monthlyTotals
                }
                if filter.isNarrowing {
                    foundTotal
                }
                Section("구독") {
                    if subscriptions.isEmpty {
                        Text("등록된 구독이 없어요")
                            .foregroundStyle(Color.supporting)
                    }
                    let renewals = sortedRenewals
                    if !subscriptions.isEmpty && renewals.isEmpty {
                        Text("조건에 맞는 구독이 없어요")
                            .foregroundStyle(Color.supporting)
                        Button("조건 지우기") { filter = RecordFilter() }
                    }
                    ForEach(renewals) { renewal in
                        Button {
                            edit(renewal.subscription)
                        } label: {
                            SubscriptionRow(
                                subscription: renewal.subscription,
                                renewalDate: renewal.date,
                                today: today,
                                showsYearlyCost: order == .yearlyCost
                            )
                        }
                        .buttonStyle(.plain)
                        .swipeActions(edge: .leading, allowsFullSwipe: false) {
                            if renewal.subscription.isActive {
                                Button("중지", systemImage: "pause.fill") {
                                    pause(renewal.subscription)
                                }
                                .tint(.gray)
                            } else {
                                Button("다시 시작", systemImage: "play.fill") {
                                    resume(renewal.subscription)
                                }
                                .tint(.blue)
                            }
                        }
                        .swipeActions {
                            Button("삭제", systemImage: "trash") {
                                deletion = Deletion(renewal.subscription)
                            }
                            .tint(.red)
                        }
                    }
                }
                if !monthlyExpenses.isEmpty {
                    monthlySection
                }
            }
            .onAppear(perform: findMonthlyExpenses)
            .onChange(of: subscriptions.count, findMonthlyExpenses)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let deleted {
                    UndoBar(message: "'\(deleted.name)' 구독을 지웠어요") {
                        restore(deleted)
                    } close: {
                        self.deleted = nil
                    }
                    .id(deleted.id)
                }
            }
            .onDisappear { deleted = nil }
            .navigationTitle("구독 가계부")
            .searchable(
                text: $filter.query,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "구독 이름, 메모, 금액"
            )
            .toolbar {
                FilterMenu(
                    filter: $filter,
                    showsActivity: true,
                    tags: NoteTags.distinct(in: subscriptions.map(\.note))
                ) {
                    Picker("순서", selection: $order) {
                        ForEach(SubscriptionOrder.allCases, id: \.self) { Text($0.displayName) }
                    }
                }
                Menu("CSV 파일", systemImage: "doc.text") {
                    if let file = exportFile {
                        ShareLink(item: file, preview: SharePreview(file.name)) {
                            Label("CSV 내보내기", systemImage: "square.and.arrow.up")
                        }
                    }
                    Button("CSV 가져오기", systemImage: "square.and.arrow.down") {
                        isChoosingFile = true
                    }
                }
                Button("추가", systemImage: "plus") {
                    editor = .add(SubscriptionDraft(today: .now, calendar: calendar))
                }
            }
            .sheet(item: $editor) { editor in
                switch editor {
                case .add(let draft):
                    SubscriptionFormView(draft: draft)
                case .edit(let draft, let subscription):
                    SubscriptionFormView(draft: draft, subscription: subscription)
                }
            }
            .recordImporter(.subscriptions, isPresented: $isChoosingFile, errorMessage: $errorMessage) { url in
                let file = try await ImportSource.read(url) { [calendar] in
                    try SubscriptionImport($0, calendar: calendar)
                }
                let plan = try SubscriptionStore(context: modelContext).plan(for: file, calendar: calendar)
                preview = ImportPreview(file: file, plan: plan)
            }
            .sheet(item: $preview) {
                SubscriptionImportView(file: $0.file, plan: $0.plan)
            }
            .alert(
                deletion.map { "\($0.name) 구독을 삭제할까요?" } ?? "",
                isPresented: Binding(
                    get: { deletion != nil },
                    set: { if !$0 { deletion = nil } }
                ),
                presenting: deletion
            ) { deletion in
                if deletion.canPause {
                    Button("중지") { pause(deletion.subscription) }
                }
                Button("삭제", role: .destructive) { delete(deletion.subscription) }
                Button("취소", role: .cancel) {}
            } message: { deletion in
                Text(deletion.message)
            }
            .alert(
                errorMessage ?? "",
                isPresented: Binding(
                    get: { errorMessage != nil },
                    set: { if !$0 { errorMessage = nil } }
                )
            ) {
                Button("확인", role: .cancel) {}
            }
        }
    }

    @ViewBuilder
    private var foundTotal: some View {
        let found = filter.subscriptions(in: subscriptions).filter(\.isActive)
        let totals = try? SpendingCalculator.monthlyFixedTotalsByCurrency(of: found.map { try $0.charge() })
        if !found.isEmpty, let totals {
            Section {
                AdaptiveRow {
                    Text([filter.tag, "찾은 구독 \(found.count)개"].compactMap { $0 }.joined(separator: " "))
                } trailing: {
                    Text("한 달 \(totals.formattedList(locale: locale))")
                }
                .font(.headline)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var monthlySection: some View {
        Section {
            ForEach(monthlyExpenses) { expense in
                Button {
                    editor = .add(
                        SubscriptionDraft(monthly: expense, today: .now, calendar: calendar, locale: locale)
                    )
                } label: {
                    AdaptiveRow {
                        Text(expense.latest.title)
                    } trailing: {
                        Text(expense.latest.money.formatted(locale: locale))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("구독 추가 화면을 채워요. 저장하기 전에 고칠 수 있어요")
            }
        } header: {
            Text("매달 쓰는 지출")
                .foregroundStyle(Color.supporting)
        } footer: {
            Text("석 달 동안 매달 같은 금액을 썼어요. 누르면 구독으로 추가할 수 있어요.")
                .foregroundStyle(Color.supporting)
        }
    }

    private func findMonthlyExpenses() {
        monthlyExpenses = (try? ExpenseStore(context: modelContext).monthlyExpenses(calendar: calendar)) ?? []
    }

    private var exportFile: CSVFile? {
        guard
            !subscriptions.isEmpty,
            let rows = try? subscriptions.map({ try $0.exportRow(today: .now, calendar: calendar) })
        else { return nil }
        let exporter = CSVExporter(calendar: calendar)
        return CSVFile(name: "subscriptions.csv") { exporter.subscriptions(rows) }
    }

    private var sortedRenewals: [Renewal] {
        let visible = filter.subscriptions(in: subscriptions)
        switch order {
        case .nextPayment:
            return visible.map(renewal)
                .sorted { ($0.date, $0.subscription.name) < ($1.date, $1.subscription.name) }
        case .yearlyCost:
            return RecurringSubscription.mostExpensiveFirst(visible).map(renewal)
        }
    }

    private func renewal(of subscription: RecurringSubscription) -> Renewal {
        Renewal(
            subscription: subscription,
            date: subscription.upcomingRenewal(onOrAfter: today, calendar: calendar)
        )
    }

    @ViewBuilder
    private var monthlyTotals: some View {
        switch totals {
        case .success(let amounts) where amounts.isEmpty:
            Text(Money.zero(.krw).formatted(locale: locale))
        case .success(let amounts):
            ForEach(amounts, id: \.currency) { money in
                Text(money.formatted(locale: locale))
            }
            if let yearlyTotals {
                LabeledContent("1년 비용", value: yearlyTotals.formattedList(locale: locale))
                    .foregroundStyle(Color.supporting)
            }
            WonTotalLink(totals: amounts)
            IncomeShareRow(monthlyCosts: amounts)
            if let costs = costsByCategory, costs.categories.count > 1 {
                DisclosureGroup("분류별로 보기") {
                    ForEach(costs.categories) { CategorySummaryRow(summary: $0) }
                }
            }
            NavigationLink("끊으면 아낄 돈 보기") { PossibleSavingsView() }
        case .failure:
            Text("합계를 계산할 수 없어요")
                .foregroundStyle(Color.warning)
        }
    }

    private var totals: Result<[Money], Error> {
        Result { try SpendingCalculator.monthlyFixedTotalsByCurrency(of: activeCharges()) }
    }

    private var yearlyTotals: [Money]? {
        try? SpendingCalculator.yearlyFixedTotalsByCurrency(of: activeCharges())
    }

    private var costsByCategory: FixedCostByCategory? {
        try? FixedCostByCategory(
            charges: subscriptions.filter(\.isActive).map { ($0.category, try $0.charge()) }
        )
    }

    private func activeCharges() throws -> [RecurringCharge] {
        try subscriptions.filter(\.isActive).map { try $0.charge() }
    }

    private func edit(_ subscription: RecurringSubscription) {
        do {
            let draft = try SubscriptionDraft(
                subscription: subscription,
                calendar: calendar,
                locale: locale
            )
            editor = .edit(draft, subscription)
        } catch {
            errorMessage = "이 구독을 열 수 없어요"
        }
    }

    private func pause(_ subscription: RecurringSubscription) {
        do {
            try SubscriptionStore(context: modelContext).pause(subscription, calendar: calendar)
        } catch {
            errorMessage = "중지하지 못했어요"
        }
    }

    private func resume(_ subscription: RecurringSubscription) {
        do {
            try SubscriptionStore(context: modelContext).resume(subscription, calendar: calendar)
        } catch {
            errorMessage = "다시 시작하지 못했어요"
        }
    }

    private func delete(_ subscription: RecurringSubscription) {
        do {
            deleted = try SubscriptionStore(context: modelContext).delete(subscription)
        } catch {
            errorMessage = "삭제하지 못했어요"
        }
    }

    private func restore(_ subscription: DeletedSubscription) {
        do {
            try SubscriptionStore(context: modelContext).restore(subscription)
            deleted = nil
        } catch {
            errorMessage = "되돌리지 못했어요"
        }
    }
}
