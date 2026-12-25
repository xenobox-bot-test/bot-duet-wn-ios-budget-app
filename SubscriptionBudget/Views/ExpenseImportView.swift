import SwiftData
import SwiftUI

struct ExpenseImportView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @State private var errorMessage: String?

    let file: ExpenseImport
    let newRows: [ExpenseImport.Row]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("새로 추가", value: "\(newRows.count)건")
                    LabeledContent("이미 있어서 건너뜀", value: "\(file.rows.count - newRows.count)건")
                    LabeledContent("읽을 수 없어서 뺌", value: "\(file.rejectedRows.count)건")
                    Text(explanation)
                        .font(.footnote)
                        .foregroundStyle(Color.supporting)
                        .fixedSize(horizontal: false, vertical: true)
                    if let errorMessage {
                        Text(errorMessage)
                            .foregroundStyle(Color.warning)
                    }
                }
                if !file.rejectedRows.isEmpty {
                    Section("읽을 수 없는 줄") {
                        ForEach(file.rejectedRows) { row in
                            VStack(alignment: .leading) {
                                Text("\(row.id)행")
                                Text(row.problem.message)
                                    .font(.caption)
                                    .foregroundStyle(Color.warning)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
                if !newRows.isEmpty {
                    Section("추가할 지출") {
                        ForEach(newRows) { row in
                            ExpenseRowContent(
                                title: row.values.title,
                                category: row.values.category,
                                date: row.values.spentAt,
                                showsYear: true,
                                amount: row.values.money.formatted(locale: locale)
                            )
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
            .navigationTitle("지출 가져오기")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("\(newRows.count)건 추가", action: save)
                        .disabled(newRows.isEmpty)
                }
            }
        }
    }

    private var explanation: String {
        newRows.isEmpty
            ? "추가할 지출이 없어요. 지금 있는 기록은 그대로예요."
            : "추가를 누르기 전에는 아무것도 저장하지 않아요. 날짜, 내용, 분류, 금액, 메모가 모두 같은 지출은 이미 있는 것으로 봐요."
    }

    private func save() {
        do {
            try ExpenseStore(context: modelContext).addNewRows(in: file, calendar: calendar)
            dismiss()
        } catch {
            errorMessage = "저장하지 못했어요. 아무것도 추가하지 않았어요."
        }
    }
}
