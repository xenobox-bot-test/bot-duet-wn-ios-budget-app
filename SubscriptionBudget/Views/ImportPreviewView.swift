import SwiftUI

struct ImportPreview<Values: Equatable & Sendable>: Identifiable {
    let id = UUID()
    let file: ImportFile<Values>
    let plan: ImportPlan<Values>
}

struct ImportDifference: Equatable {
    let field: String
    let recorded: String
    let imported: String
}

struct ImportPreviewView<Values: Equatable & Sendable, RowContent: View>: View {
    @Environment(\.dismiss) private var dismiss
    @State private var isSaving = false
    @State private var errorMessage: String?

    let noun: String
    let rejectedRows: [RejectedRow]
    let plan: ImportPlan<Values>
    let explanation: String
    var warning: String?
    let name: (Values) -> String
    let differences: (_ recorded: Values, _ imported: Values) -> [ImportDifference]
    let save: () async throws -> Void
    @ViewBuilder let rowContent: (Values) -> RowContent

    var body: some View {
        NavigationStack {
            List {
                summary
                if !plan.conflicts.isEmpty {
                    Section("앱과 파일이 달라서 앱의 내용을 두는 \(noun)") {
                        ForEach(plan.conflicts, content: conflictRow)
                    }
                }
                if !rejectedRows.isEmpty {
                    Section("읽을 수 없는 줄") {
                        ForEach(rejectedRows) { row in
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
                if !plan.newRows.isEmpty {
                    Section("추가할 \(noun)") {
                        ForEach(plan.newRows) { row in
                            rowContent(row.values)
                                .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
            .navigationTitle("\(noun) 가져오기")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("\(plan.newRows.count)건 추가", action: add)
                        .disabled(plan.newRows.isEmpty || isSaving)
                }
            }
        }
    }

    private var summary: some View {
        Section {
            LabeledContent("새로 추가", value: "\(plan.newRows.count)건")
            LabeledContent("이미 있어서 건너뜀", value: "\(plan.unchangedCount)건")
            LabeledContent("앱의 내용을 그대로 둠", value: "\(plan.conflicts.count)건")
            LabeledContent("읽을 수 없어서 뺌", value: "\(rejectedRows.count)건")
            Text(
                plan.newRows.isEmpty
                    ? "추가할 \(noun)이 없어요. 지금 있는 기록은 그대로예요."
                    : "추가를 누르기 전에는 아무것도 저장하지 않아요. \(explanation)"
            )
            .font(.footnote)
            .foregroundStyle(Color.supporting)
            .fixedSize(horizontal: false, vertical: true)
            if let warning, !plan.newRows.isEmpty {
                WarningRow(text: warning)
            }
            if let errorMessage {
                Text(errorMessage)
                    .foregroundStyle(Color.warning)
            }
        }
    }

    private func conflictRow(_ conflict: ImportPlan<Values>.Conflict) -> some View {
        VStack(alignment: .leading) {
            Text(name(conflict.recorded ?? conflict.row.values))
            Text(description(of: conflict))
                .font(.caption)
                .foregroundStyle(Color.supporting)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private func description(of conflict: ImportPlan<Values>.Conflict) -> String {
        guard let recorded = conflict.recorded else {
            return "앱에 있는 기록을 읽을 수 없어서 바꾸지 않아요"
        }
        return differences(recorded, conflict.row.values)
            .map { "\($0.field): 앱 \($0.recorded), 파일 \($0.imported)" }
            .joined(separator: "\n")
    }

    private func add() {
        isSaving = true
        Task {
            do {
                try await save()
                dismiss()
            } catch {
                errorMessage = "저장하지 못했어요. 아무것도 추가하지 않았어요."
                isSaving = false
            }
        }
    }
}
