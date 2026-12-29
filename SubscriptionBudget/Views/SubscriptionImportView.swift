import SwiftData
import SwiftUI

struct SubscriptionImportView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.reminderCenter) private var reminderCenter

    let file: SubscriptionImport
    let plan: SubscriptionImportPlan

    var body: some View {
        ImportPreviewView(
            noun: "구독",
            rejectedRows: file.rejectedRows,
            plan: plan,
            explanation: explanation,
            warning: warning,
            name: \.name,
            differences: differences,
            save: save
        ) { record in
            SubscriptionRowContent(
                name: record.name,
                category: record.category,
                date: record.upcomingRenewal(onOrAfter: .now, calendar: calendar),
                amount: record.money.formatted(locale: locale),
                status: record.isActive ? record.cycle.displayName : "중지됨",
                note: record.note
            )
        }
    }

    private var reminderCount: Int {
        plan.newRows.filter { $0.values.reminder != nil }.count
    }

    private var explanation: String {
        let kept = "앱에 이미 있는 구독은 파일과 달라도 앱의 내용을 그대로 둬요."
        guard reminderCount > 0 else { return kept }
        return kept
            + " 결제 알림이 있는 구독 \(reminderCount)건은 알림이 허용되어 있지 않으면 알림을 끄고 추가해요."
    }

    private var warning: String? {
        let losses: [(column: String, text: String)] = [
            ("paused_at", "중지한 날"),
            ("pauses", "예전 중지 기간"),
            ("past_terms", "지난 가격과 주기"),
            ("past_categories", "지난 분류"),
            ("renewal_anchor_at", "29~31일 결제일"),
            ("reminder_days_before", "결제 알림")
        ]
        let missing = losses.filter { file.missingColumns.contains($0.column) }.map { $0.text }
        guard !missing.isEmpty else { return nil }
        var sentences = ["이 파일에 없어서 되살릴 수 없어요: \(missing.joined(separator: ", "))."]
        if file.missingColumns.contains("past_terms") || file.missingColumns.contains("past_categories") {
            sentences.append("지난달까지의 결제도 파일에 적힌 값으로 계산해요.")
        }
        if plan.newRows.contains(where: { !$0.values.isActive && $0.values.pausedAt == nil }) {
            sentences.append("중지한 구독의 지난 결제는 합계에 들어가지 않아요.")
        }
        return sentences.joined(separator: " ")
    }

    private func save() async throws {
        var keepsReminders = true
        if reminderCount > 0 {
            keepsReminders = await reminderCenter.requestAuthorization()
        }
        try SubscriptionStore(context: modelContext).addNewRows(
            in: file,
            keepingReminders: keepsReminders,
            calendar: calendar
        )
    }

    private func differences(
        _ recorded: SubscriptionRecord,
        _ imported: SubscriptionRecord
    ) -> [ImportDifference] {
        let exporter = CSVExporter(calendar: calendar)
        var fields: [(String, (SubscriptionRecord) -> String)] = [
            ("이름", { $0.name }),
            ("금액", { $0.money.formatted(locale: locale) }),
            ("분류", { $0.category.displayName }),
            ("주기", { $0.cycle.displayName }),
            ("시작일", { day($0.startedAt) }),
            ("상태", { $0.isActive ? "사용 중" : "중지됨" })
        ]
        if file.hasDetails {
            fields += [
                ("결제 기준일", { day($0.renewalAnchor) }),
                ("중지한 날", { $0.pausedAt.map(day) ?? "" }),
                ("예전 중지 기간", exporter.pauses),
                ("지난 가격", exporter.pastTerms),
                ("지난 분류", exporter.pastCategories),
                ("결제 알림", { $0.reminder?.displayName ?? "끄기" })
            ]
        }
        if file.hasNotes {
            fields.append(("메모", { $0.note }))
        }
        return fields.compactMap { field, text in
            let before = text(recorded), after = text(imported)
            guard before != after else { return nil }
            return ImportDifference(
                field: field,
                recorded: before.isEmpty ? "없음" : before,
                imported: after.isEmpty ? "없음" : after
            )
        }
    }

    private func day(_ date: Date) -> String {
        date.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
                .year().month().day()
        )
    }
}
