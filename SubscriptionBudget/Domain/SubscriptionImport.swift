import Foundation

typealias SubscriptionImport = ImportFile<SubscriptionRecord>
typealias SubscriptionImportPlan = ImportPlan<SubscriptionRecord>

extension ImportFile where Values == SubscriptionRecord {
    init(_ document: CSVDocument, calendar: Calendar) throws {
        try self.init(
            document,
            required: CSVExporter.subscriptionColumns,
            optional: CSVExporter.subscriptionDetailColumns,
            calendar: calendar
        ) { try $0.subscription(calendar: calendar) }
    }

    var hasDetails: Bool {
        missingColumns.isSubset(of: ["id", "note"])
    }

    var hasNotes: Bool {
        !missingColumns.contains("note")
    }

    func comparable(_ record: SubscriptionRecord, calendar: Calendar) -> SubscriptionRecord {
        var record = record.atStartOfDays(in: calendar)
        if !hasNotes { record.note = "" }
        return hasDetails ? record : record.withoutDetails()
    }

    func plan(
        besides recorded: [RecordedEntry<SubscriptionRecord>],
        calendar: Calendar
    ) -> SubscriptionImportPlan {
        ImportPlan(
            rows,
            besides: recorded,
            identity: { comparable($0, calendar: calendar) },
            likeness: { record in
                let record = record.atStartOfDays(in: calendar)
                return SubscriptionLikeness(name: record.name, startedAt: record.startedAt)
            }
        )
    }
}

private struct SubscriptionLikeness: Hashable {
    let name: String
    let startedAt: Date
}

private extension CSVRow {
    func subscription(calendar: Calendar) throws -> SubscriptionRecord {
        let name = text("name")
        guard !name.isEmpty else { throw ImportProblem.emptyName }
        guard let cycle = BillingCycle(rawValue: text("cycle").lowercased()) else {
            throw ImportProblem.unknownCycle(text("cycle"))
        }
        let isActive = try flag("active")
        let startedAt = try day("started_at")
        let pausedAt = try optionalDay("paused_at")
        guard !isActive || pausedAt == nil else {
            throw ImportProblem.invalidDetail(column: "paused_at", text("paused_at"))
        }
        let anchor = try renewalAnchor(cycle: cycle, startedAt: startedAt, calendar: calendar)
        guard calendar.startOfDay(for: anchor) >= calendar.startOfDay(for: startedAt) else {
            throw ImportProblem.renewalBeforeStart
        }
        return SubscriptionRecord(
            name: name,
            category: try category(),
            money: try money(),
            cycle: cycle,
            startedAt: startedAt,
            renewalAnchor: anchor,
            isActive: isActive,
            pausedAt: pausedAt,
            pauses: try pauses(),
            pastTerms: try pastTerms(),
            pastCategories: try pastCategories(),
            reminder: try reminder(),
            note: text("note")
        )
    }

    private func renewalAnchor(
        cycle: BillingCycle,
        startedAt: Date,
        calendar: Calendar
    ) throws -> Date {
        let next = try day("next_renewal_at")
        guard let anchor = try optionalDay("renewal_anchor_at") else { return next }
        let expected = RenewalSchedule(cycle: cycle, startedAt: startedAt, nextRenewalAt: anchor)
            .nextPayment(onOrAfter: next, calendar: calendar)
        return calendar.isDate(expected, inSameDayAs: next) ? anchor : next
    }

    private func pauses() throws -> [PausePeriod] {
        let pauses = try entries("pauses") { (entry) -> PausePeriod? in
            let days = entry.split(separator: "~").map { day(from: String($0)) }
            guard days.count == 2, let first = days[0], let last = days[1], first <= last else {
                return nil
            }
            return PausePeriod(pausedAt: first, resumedAt: last)
        }
        try requireOrder(of: pauses, in: "pauses") { $0.resumedAt <= $1.pausedAt }
        return pauses
    }

    private func pastTerms() throws -> [PastTerms] {
        let terms = try entries("past_terms") { (entry) -> PastTerms? in
            let parts = entry.split(separator: " ").map(String.init)
            guard
                parts.count == 5,
                let month = self.month(from: parts[0]),
                let currency = Currency(rawValue: parts[2].uppercased()),
                let money = self.money(parts[1], currency: currency),
                let cycle = BillingCycle(rawValue: parts[3].lowercased()),
                let renewal = self.day(from: parts[4])
            else { return nil }
            return PastTerms(
                amountMinorUnits: money.minorUnits,
                currencyCode: currency.rawValue,
                billingCycleCode: cycle.rawValue,
                nextRenewalAt: renewal,
                endsBeforeMonth: month
            )
        }
        try requireOrder(of: terms, in: "past_terms") { $0.endsBeforeMonth < $1.endsBeforeMonth }
        return terms
    }

    private func pastCategories() throws -> [PastCategory] {
        let categories = try entries("past_categories") { (entry) -> PastCategory? in
            let parts = entry.split(separator: " ").map(String.init)
            guard
                parts.count == 2,
                let month = self.month(from: parts[0]),
                let category = SpendingCategory(rawValue: parts[1].lowercased())
            else { return nil }
            return PastCategory(categoryCode: category.rawValue, endsBeforeMonth: month)
        }
        try requireOrder(of: categories, in: "past_categories") {
            $0.endsBeforeMonth < $1.endsBeforeMonth
        }
        return categories
    }

    private func reminder() throws -> ReminderTiming? {
        let days = text("reminder_days_before")
        guard !days.isEmpty else { return nil }
        guard let timing = Int(days).flatMap(ReminderTiming.init(rawValue:)) else {
            throw ImportProblem.invalidDetail(column: "reminder_days_before", days)
        }
        return timing
    }

    private func flag(_ name: String) throws -> Bool {
        switch text(name).lowercased() {
        case "true": true
        case "false": false
        default: throw ImportProblem.unknownActivity(text(name))
        }
    }

    private func entries<Entry>(_ column: String, _ read: (String) -> Entry?) throws -> [Entry] {
        try text(column)
            .split(separator: ";")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { entry in
                guard let value = read(entry) else {
                    throw ImportProblem.invalidDetail(column: column, entry)
                }
                return value
            }
    }

    private func requireOrder<Entry>(
        of entries: [Entry],
        in column: String,
        _ isBefore: (Entry, Entry) -> Bool
    ) throws {
        guard zip(entries, entries.dropFirst()).allSatisfy({ isBefore($0, $1) }) else {
            throw ImportProblem.invalidDetail(column: column, text(column))
        }
    }

    private func month(from text: String) -> Int? {
        guard text.first == "<" else { return nil }
        let parts = text.dropFirst().split(separator: "-")
        guard
            parts.count == 2,
            parts[0].count == 4,
            let year = Int(parts[0]),
            let month = Int(parts[1]),
            (1...12).contains(month)
        else { return nil }
        return year * 12 + month - 1
    }
}
