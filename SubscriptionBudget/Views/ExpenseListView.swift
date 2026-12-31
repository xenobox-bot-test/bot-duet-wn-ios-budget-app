import SwiftData
import SwiftUI

struct ExpenseListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Query private var expenses: [Expense]
    @State private var filter = RecordFilter()
    @AppStorage("expenseOrder") private var order = ExpenseOrder.newest
    @State private var editor: ExpenseEditor?
    @State private var isChoosingFile = false
    @State private var preview: ImportPreview<ValidExpense>?
    @State private var errorMessage: String?
    @State private var deleted: [DeletedExpense] = []
    @State private var moved: MovedExpenses?
    @State private var tagged: TaggedExpenses?
    @State private var selection: Set<UUID>?
    @State private var isChoosingDays = false
    @State private var showsLater = false

    var body: some View {
        NavigationStack {
            List {
                if filter.isNarrowing {
                    foundTotal(visibleExpenses)
                } else {
                    laterToggle(laterExpenses)
                }
                ForEach(groups) { group in
                    Section {
                        ForEach(group.expenses, content: row)
                    } header: {
                        header(group)
                    }
                }
            }
            .overlay {
                if expenses.isEmpty {
                    ContentUnavailableView("기록한 지출이 없어요", systemImage: "creditcard")
                } else if visibleExpenses.isEmpty, laterExpenses.isEmpty {
                    ContentUnavailableView {
                        Label("조건에 맞는 지출이 없어요", systemImage: "magnifyingglass")
                    } actions: {
                        Button("조건 지우기") { filter = RecordFilter() }
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if selection != nil {
                    let chosen = selectedExpenses
                    SelectionBar(
                        count: chosen.count,
                        total: chosen.isEmpty ? nil : total(chosen),
                        changeCategory: moveSelected
                    ) {
                        delete(chosen)
                    }
                } else if let first = deleted.first {
                    UndoBar(message: deletionMessage(first), undo: restore) { deleted = [] }
                        .id(first.id)
                } else if let moved {
                    UndoBar(message: "\(moved.category.displayName) 분류로 \(moved.count)건을 옮겼어요") {
                        moveBack(moved)
                    } close: {
                        self.moved = nil
                    }
                    .id(moved.id)
                } else if let tagged {
                    UndoBar(message: "\(tagged.count)건에 \(tagged.tag) 태그를 붙였어요") {
                        detach(tagged)
                    } close: {
                        self.tagged = nil
                    }
                    .id(tagged.id)
                }
            }
            .onDisappear {
                deleted = []
                moved = nil
                tagged = nil
                selection = nil
            }
            .navigationTitle("지출")
            .searchable(
                text: $filter.query,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "내용, 메모, 금액"
            )
            .toolbar { toolbarItems }
            .expenseSheet($editor)
            .onChange(of: filter.period) { _, period in
                if period != .all { filter.days = nil }
            }
            .sheet(isPresented: $isChoosingDays) {
                DayRangeView(days: filter.days ?? .thisMonth(today: .now, calendar: calendar)) { days in
                    filter.period = .all
                    filter.days = days
                }
            }
            .recordImporter(.expenses, isPresented: $isChoosingFile, errorMessage: $errorMessage) { url in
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

    @ToolbarContentBuilder
    private var toolbarItems: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            if selection != nil {
                Button("완료") { selection = nil }
            } else if !expenses.isEmpty {
                Button("선택") {
                    deleted = []
                    moved = nil
                    tagged = nil
                    selection = []
                }
            }
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            if selection != nil {
                TagSelectionMenu(
                    count: selectedExpenses.count,
                    recent: NoteTags.recent(in: expenses.sorted { $0.spentAt > $1.spentAt }.map(\.note)),
                    attach: tagSelected
                )
                Button(selectsEverything ? "모두 해제" : "모두 선택") {
                    selection = selectsEverything ? [] : Set(visibleExpenses.map(\.id))
                }
            } else {
                listActions
            }
        }
    }

    @ViewBuilder
    private var listActions: some View {
        FilterMenu(
            filter: $filter,
            showsPeriod: true,
            showsReceipt: true,
            tags: NoteTags.distinct(in: expenses.map(\.note)),
            chooseDays: { isChoosingDays = true }
        ) {
            Picker("순서", selection: $order) {
                ForEach(ExpenseOrder.allCases, id: \.self) { Text($0.displayName) }
            }
        }
        Menu("CSV 파일", systemImage: "doc.text") {
            if filter.isNarrowing, let file = exportFile(of: visibleExpenses, named: "expenses-found.csv") {
                ShareLink(item: file, preview: SharePreview(file.name)) {
                    Label("찾은 \(visibleExpenses.count)건만 내보내기", systemImage: "line.3.horizontal.decrease")
                }
            }
            if filter.hasReceipt {
                let files = ReceiptFile.files(of: visibleExpenses, calendar: calendar)
                if !files.isEmpty {
                    ShareLink(items: files) { SharePreview($0.name) } label: {
                        Label("영수증 사진 \(files.count)장 보내기", systemImage: "paperclip")
                    }
                }
            }
            if let file = exportFile(of: expenses, named: "expenses.csv") {
                ShareLink(item: file, preview: SharePreview(file.name)) {
                    Label(filter.isNarrowing ? "모두 내보내기" : "CSV 내보내기", systemImage: "square.and.arrow.up")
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

    private func row(_ expense: Expense) -> some View {
        Button {
            if selection == nil {
                edit(expense)
            } else {
                selection?.formSymmetricDifference([expense.id])
            }
        } label: {
            HStack {
                if selection != nil, !dynamicTypeSize.isAccessibilitySize {
                    Image(systemName: isSelected(expense) ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isSelected(expense) ? Color.accentColor : Color.supporting)
                        .accessibilityHidden(true)
                }
                ExpenseRow(expense: expense, showsYear: order == .largest || order == .titles)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected(expense) ? .isSelected : [])
        .listRowBackground(isSelected(expense) ? chosenBackground : nil)
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            if selection == nil {
                Button("다시 기록", systemImage: "plus.square.on.square") {
                    recordAgain(expense)
                }
                .tint(.blue)
            }
        }
        .swipeActions(edge: .trailing) {
            if selection == nil {
                Button("삭제", systemImage: "trash", role: .destructive) {
                    delete([expense])
                }
            }
        }
    }

    private var chosenBackground: some View {
        Color.chosen.overlay(alignment: .leading) {
            Color.chosenEdge.frame(width: 8)
        }
    }

    private func isSelected(_ expense: Expense) -> Bool {
        selection?.contains(expense.id) == true
    }

    private var selectedExpenses: [Expense] {
        guard let selection, !selection.isEmpty else { return [] }
        return visibleExpenses.filter { selection.contains($0.id) }
    }

    private var selectsEverything: Bool {
        let count = selectedExpenses.count
        return count > 0 && count == visibleExpenses.count
    }

    private var groups: [ExpenseGroup] {
        ExpenseGroup.groups(of: visibleExpenses, by: order, calendar: calendar)
    }

    private var visibleExpenses: [Expense] {
        filter.isNarrowing || showsLater
            ? filter.expenses(in: expenses, today: .now, calendar: calendar)
            : UpcomingExpenses(expenses, today: .now, calendar: calendar).untilThisMonth
    }

    private var laterExpenses: [Expense] {
        filter.isNarrowing ? [] : UpcomingExpenses(expenses, today: .now, calendar: calendar).later
    }

    @ViewBuilder
    private func laterToggle(_ later: [Expense]) -> some View {
        if !later.isEmpty {
            Section {
                Button {
                    showsLater.toggle()
                } label: {
                    AdaptiveRow {
                        Label(
                            "다음 달부터 나갈 지출 \(later.count)건",
                            systemImage: showsLater ? "chevron.down" : "chevron.right"
                        )
                    } trailing: {
                        Text(total(later))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityValue(showsLater ? "펼침" : "접힘")
            }
        }
    }

    private func exportFile(of expenses: [Expense], named name: String) -> CSVFile? {
        guard
            !expenses.isEmpty,
            let rows = try? expenses.map({ try $0.exportRow(calendar: calendar) })
        else { return nil }
        let exporter = CSVExporter(calendar: calendar)
        return CSVFile(name: name) { exporter.expenses(rows) }
    }

    private func header(_ group: ExpenseGroup) -> some View {
        AdaptiveRow {
            switch group.kind {
            case .month(let month): Text(month, format: .dateTime.year().month())
            case .day(let day): Text(day, format: dayStyle(day))
            case .title(let title):
                Text("\(name(of: group) ?? title) \(group.expenses.count)건")
            case .currency(let code): Text("\(code) 금액 큰 순")
            }
        } trailing: {
            Text(total(group.expenses))
        }
        .foregroundStyle(Color.supporting)
    }

    private func name(of group: ExpenseGroup) -> String? {
        group.expenses.first.map { InstalmentTitle($0.title).name }
    }

    private func dayStyle(_ day: Date) -> Date.FormatStyle {
        let style = Date.FormatStyle.dateTime.month().day().weekday(.wide)
        return calendar.isDate(day, equalTo: .now, toGranularity: .year) ? style : style.year()
    }

    @ViewBuilder
    private func foundTotal(_ expenses: [Expense]) -> some View {
        if !expenses.isEmpty {
            Section {
                AdaptiveRow {
                    Text([filter.tag, "찾은 지출 \(expenses.count)건"].compactMap { $0 }.joined(separator: " "))
                } trailing: {
                    Text(total(expenses))
                }
                .font(.headline)
                .accessibilityElement(children: .combine)
                if let days = filter.days {
                    Text("\(day(days.first))부터 \(day(days.last))까지")
                        .font(.subheadline)
                        .foregroundStyle(Color.supporting)
                }
                if let average = averageText(expenses) {
                    Text(average)
                        .font(.subheadline)
                        .foregroundStyle(Color.supporting)
                }
            }
        }
    }

    private func day(_ date: Date) -> String {
        date.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
                .year().month().day()
        )
    }

    private func averageText(_ expenses: [Expense]) -> String? {
        guard
            let amounts = try? expenses.map({ try $0.datedAmount(in: calendar) }),
            let found = FoundSpending(expenses: amounts, today: .now, calendar: calendar)
        else { return nil }
        let average = "한 번에 평균 \(found.average.formatted(locale: locale))"
        return found.latest.map { "\(average), 마지막은 \($0.displayText)" } ?? average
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

    private func moveSelected(to category: SpendingCategory) {
        do {
            let moved = try ExpenseStore(context: modelContext).move(selectedExpenses, to: category)
            self.moved = moved.count > 0 ? moved : nil
            selection = nil
        } catch {
            errorMessage = "분류를 바꾸지 못했어요"
        }
    }

    private func tagSelected(with tag: String) {
        do {
            let tagged = try ExpenseStore(context: modelContext).attach(tag, to: selectedExpenses)
            self.tagged = tagged.count > 0 ? tagged : nil
            selection = nil
        } catch {
            errorMessage = "태그를 붙이지 못했어요"
        }
    }

    private func detach(_ tagged: TaggedExpenses) {
        do {
            try ExpenseStore(context: modelContext).detach(tagged)
            self.tagged = nil
        } catch {
            errorMessage = "되돌리지 못했어요"
        }
    }

    private func moveBack(_ moved: MovedExpenses) {
        do {
            try ExpenseStore(context: modelContext).moveBack(moved)
            self.moved = nil
        } catch {
            errorMessage = "되돌리지 못했어요"
        }
    }

    private func delete(_ expenses: [Expense]) {
        do {
            deleted = try ExpenseStore(context: modelContext).delete(expenses)
            moved = nil
            tagged = nil
            selection = nil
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
