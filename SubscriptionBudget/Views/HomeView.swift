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

    @Environment(\.modelContext) private var modelContext
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Query private var subscriptions: [RecurringSubscription]
    @State private var filter = RecordFilter()
    @State private var editor: Editor?
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                Section("월 고정 지출") {
                    monthlyTotals
                }
                Section("구독") {
                    if subscriptions.isEmpty {
                        Text("등록된 구독이 없어요")
                            .foregroundStyle(.secondary)
                    }
                    let renewals = sortedRenewals
                    if !subscriptions.isEmpty && renewals.isEmpty {
                        Text("조건에 맞는 구독이 없어요")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(renewals) { renewal in
                        Button {
                            edit(renewal.subscription)
                        } label: {
                            SubscriptionRow(
                                subscription: renewal.subscription,
                                renewalDate: renewal.date
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .onDelete { offsets in
                        delete(offsets.map { renewals[$0].subscription })
                    }
                }
            }
            .navigationTitle("구독 가계부")
            .searchable(
                text: $filter.query,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "구독 이름"
            )
            .toolbar {
                FilterMenu(filter: $filter, showsActivity: true)
                if let file = exportFile {
                    ShareLink(item: file, preview: SharePreview(file.name)) {
                        Label("CSV 내보내기", systemImage: "square.and.arrow.up")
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

    private var exportFile: CSVFile? {
        guard
            !subscriptions.isEmpty,
            let rows = try? subscriptions.map({ try $0.exportRow(today: .now, calendar: calendar) })
        else { return nil }
        return CSVFile(
            name: "subscriptions.csv",
            document: CSVExporter(calendar: calendar).subscriptions(rows)
        )
    }

    private var sortedRenewals: [Renewal] {
        subscriptions
            .filter { filter.matches(subscription: $0) }
            .map {
                Renewal(
                    subscription: $0,
                    date: $0.upcomingRenewal(onOrAfter: .now, calendar: calendar)
                )
            }
            .sorted { ($0.date, $0.subscription.name) < ($1.date, $1.subscription.name) }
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
        case .failure:
            Text("합계를 계산할 수 없어요")
                .foregroundStyle(.red)
        }
    }

    private var totals: Result<[Money], Error> {
        Result {
            let charges = try subscriptions.filter(\.isActive).map { try $0.charge() }
            return try SpendingCalculator.monthlyFixedTotalsByCurrency(of: charges)
        }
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

    private func delete(_ selected: [RecurringSubscription]) {
        do {
            try SubscriptionStore(context: modelContext).delete(selected)
        } catch {
            errorMessage = "삭제하지 못했어요"
        }
    }
}
