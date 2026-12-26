import SwiftData
import SwiftUI

struct ExpenseImportView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    let file: ExpenseImport
    let plan: ExpenseImportPlan

    var body: some View {
        ImportPreviewView(
            noun: "지출",
            rejectedRows: file.rejectedRows,
            plan: plan,
            explanation: explanation,
            name: \.title,
            differences: differences,
            save: { try ExpenseStore(context: modelContext).addNewRows(in: file, calendar: calendar) }
        ) { values in
            ExpenseRowContent(
                title: values.title,
                category: values.category,
                date: values.spentAt,
                showsYear: true,
                amount: values.money.formatted(locale: locale),
                note: values.note
            )
        }
    }

    private var explanation: String {
        file.missingColumns.contains("id")
            ? "이 파일에는 같은 지출을 알아볼 번호가 없어요. 날짜, 내용, 분류, 금액, 메모가 모두 같은 지출만 이미 있는 것으로 봐서, 앱에서 고친 지출은 옛 내용이 새로 추가될 수 있어요."
            : "내보낸 뒤 앱에서 고친 지출은 앱의 내용을 그대로 두고, 파일의 내용은 가져오지 않아요."
    }

    private func differences(_ recorded: ValidExpense, _ imported: ValidExpense) -> [ImportDifference] {
        func text(_ note: String) -> String { note.isEmpty ? "없음" : note }
        return [
            ImportDifference(field: "날짜", recorded: day(recorded.spentAt), imported: day(imported.spentAt)),
            ImportDifference(field: "내용", recorded: recorded.title, imported: imported.title),
            ImportDifference(
                field: "분류",
                recorded: recorded.category.displayName,
                imported: imported.category.displayName
            ),
            ImportDifference(
                field: "금액",
                recorded: recorded.money.formatted(locale: locale),
                imported: imported.money.formatted(locale: locale)
            ),
            ImportDifference(field: "메모", recorded: text(recorded.note), imported: text(imported.note))
        ].filter { $0.recorded != $0.imported }
    }

    private func day(_ date: Date) -> String {
        date.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
                .year().month().day()
        )
    }
}
