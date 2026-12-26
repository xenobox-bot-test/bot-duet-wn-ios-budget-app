import SwiftData
import SwiftUI

struct ExpenseListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Query private var expenses: [Expense]
    @State private var filter = RecordFilter()
    @State private var order = ExpenseOrder.newest
    @State private var editor: ExpenseEditor?
    @State private var isChoosingFile = false
    @State private var preview: ImportPreview<ValidExpense>?
    @State private var errorMessage: String?
    @State private var deleted: [DeletedExpense] = []

    var body: some View {
        NavigationStack {
            List {
                if filter.isNarrowing {
                    foundTotal(visibleExpenses)
                }
                ForEach(groups) { group in
                    Section {
                        ForEach(group.expenses) { expense in
                            Button {
                                edit(expense)
                            } label: {
                                ExpenseRow(expense: expense, showsYear: order == .largest)
                            }
                            .buttonStyle(.plain)
                            .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                Button("다시 기록", systemImage: "plus.square.on.square") {
                                    recordAgain(expense)
                                }
                                .tint(.blue)
                            }
                            .swipeActions(edge: .trailing) {
                                Button("삭제", systemImage: "trash", role: .destructive) {
                                    delete(expense)
                                }
                            }
                        }
                    } header: {
                        header(group)
                    }
                }
            }
            .overlay {
                if expenses.isEmpty {
                    ContentUnavailableView("기록한 지출이 없어요", systemImage: "creditcard")
                } else if visibleExpenses.isEmpty {
                    ContentUnavailableView("조건에 맞는 지출이 없어요", systemImage: "magnifyingglass")
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let first = deleted.first {
                    UndoBar(message: deletionMessage(first), undo: restore) { deleted = [] }
                        .id(first.id)
                }
            }
            .onDisappear { deleted = [] }
            .navigationTitle("지출")
            .searchable(
                text: $filter.query,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "내용, 메모, 금액"
            )
            .toolbar {
                FilterMenu(filter: $filter, showsPeriod: true) {
                    Picker("순서", selection: $order) {
                        ForEach(ExpenseOrder.allCases, id: \.self) { Text($0.displayName) }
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
                    editor = ExpenseEditor(draft: ExpenseDraft(today: .now))
                }
            }
            .expenseSheet($editor)
            .csvImporter(.expenses, isPresented: $isChoosingFile, errorMessage: $errorMessage) { url in
                let file = try await ImportSource.read(url) { [calendar] in
                    try ExpenseImport($0, calendar: calendar)
                }
                let plan = try ExpenseStore(context: modelContext).plan(for: file, calendar: calendar)
                preview = ImportPreview(file: file, plan: plan)
            }
            .sheet(item: $preview) {
                ExpenseImportView(file: $0.file, plan: $0.plan)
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

    private var groups: [ExpenseGroup] {
        ExpenseGroup.groups(of: visibleExpenses, by: order, calendar: calendar)
    }

    private var visibleExpenses: [Expense] {
        filter.expenses(in: expenses, today: .now, calendar: calendar)
    }

    private var exportFile: CSVFile? {
        guard
            !expenses.isEmpty,
            let rows = try? expenses.map({ try $0.exportRow(calendar: calendar) })
        else { return nil }
        let exporter = CSVExporter(calendar: calendar)
        return CSVFile(name: "expenses.csv") { exporter.expenses(rows) }
    }

    private func header(_ group: ExpenseGroup) -> some View {
        AdaptiveRow {
            switch group.kind {
            case .month(let month): Text(month, format: .dateTime.year().month())
            case .currency(let code): Text("\(code) 금액 큰 순")
            }
        } trailing: {
            Text(total(group.expenses))
        }
        .foregroundStyle(Color.supporting)
    }

    @ViewBuilder
    private func foundTotal(_ expenses: [Expense]) -> some View {
        if !expenses.isEmpty {
            Section {
                AdaptiveRow {
                    Text("찾은 지출 \(expenses.count)건")
                } trailing: {
                    Text(total(expenses))
                }
                .font(.headline)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func total(_ expenses: [Expense]) -> String {
        do {
            return try SpendingCalculator
                .totalsByCurrency(of: expenses.map { try $0.money() })
                .map { $0.formatted(locale: locale) }
                .joined(separator: " + ")
        } catch {
            return "합계 확인 필요"
        }
    }

    private func edit(_ expense: Expense) {
        do {
            let draft = try ExpenseDraft(expense: expense, calendar: calendar, locale: locale)
            editor = ExpenseEditor(draft: draft, expense: expense)
        } catch {
            errorMessage = "이 지출을 열 수 없어요"
        }
    }

    private func recordAgain(_ expense: Expense) {
        do {
            let draft = try ExpenseDraft(expense: expense, calendar: calendar, locale: locale)
            editor = ExpenseEditor(draft: draft.repeated(on: .now))
        } catch {
            errorMessage = "이 지출을 다시 기록할 수 없어요"
        }
    }

    private func delete(_ expense: Expense) {
        do {
            deleted = try ExpenseStore(context: modelContext).delete([expense])
        } catch {
            errorMessage = "삭제하지 못했어요"
        }
    }

    private func deletionMessage(_ first: DeletedExpense) -> String {
        deleted.count == 1 ? "'\(first.title)' 지출을 지웠어요" : "지출 \(deleted.count)건을 지웠어요"
    }

    private func restore() {
        do {
            try ExpenseStore(context: modelContext).restore(deleted)
            deleted = []
        } catch {
            errorMessage = "되돌리지 못했어요"
        }
    }
}
