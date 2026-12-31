#if DEBUG
import Foundation
import SwiftData
import SwiftUI

enum UITestSeed {
    @MainActor
    static func stopAnimations() {
        guard ProcessInfo.processInfo.environment["UITEST_STORE"] != nil else { return }
        UIView.setAnimationsEnabled(false)
    }

    static func apply(to container: ModelContainer) throws {
        let environment = ProcessInfo.processInfo.environment
        let context = ModelContext(container)
        if let months = environment["UITEST_SUBSCRIPTION_MONTHS_AGO"].flatMap(Int.init) {
            let music = subscription("Music", won: 10_900, startedMonthsAgo: months)
            music.note = environment["UITEST_SUBSCRIPTION_NOTE"] ?? ""
            context.insert(music)
        }
        if let income = environment["UITEST_INCOME"] {
            UserDefaults.app.set(income, forKey: MonthlyIncome.key)
        }
        if environment["UITEST_RECEIPT"] != nil {
            context.insert(expenseWithReceipt())
        }
        if environment["UITEST_SAMPLE_RECORDS"] != nil {
            insertSampleRecords(into: context)
        }
        try context.save()
    }

    static var colorScheme: ColorScheme? {
        ProcessInfo.processInfo.environment["UITEST_DARK_MODE"] == nil ? nil : .dark
    }

    static func importFile(for kind: ImportKind) -> URL? {
        let url = URL.temporaryDirectory.appending(path: "import")
        guard
            let text = ProcessInfo.processInfo.environment[kind.testVariable],
            (try? Data(text.utf8).write(to: url)) != nil
        else { return nil }
        return url
    }

    private static func insertSampleRecords(into context: ModelContext) {
        context.insert(subscription("Music", won: 10_900, startedMonthsAgo: 3))
        context.insert(
            subscription(
                "온 가족이 함께 쓰는 클라우드 저장 공간",
                won: 1_234_000,
                startedMonthsAgo: 14,
                category: .productivity
            )
        )
        let paused = subscription("Video", won: 17_000, startedMonthsAgo: 5)
        paused.setActive(false, at: .now)
        context.insert(paused)
        let expenses: [(String, Money, SpendingCategory)] = [
            ("점심", Money(minorUnits: 85_000, currency: .krw), .food),
            ("친구들과 함께 간 주말 저녁 식사", Money(minorUnits: 123_450, currency: .usd), .food),
            ("택시", Money(minorUnits: 54_000, currency: .krw), .transport)
        ]
        for (title, money, category) in expenses {
            context.insert(Expense(title: title, money: money, spentAt: .now, category: category))
        }
        for months in 1...4 {
            context.insert(
                Expense(
                    title: "점심",
                    money: Money(minorUnits: 300_000 * months, currency: .krw),
                    spentAt: Calendar.current.date(byAdding: .month, value: -months, to: .now) ?? .now,
                    category: .food
                )
            )
        }
        context.insert(
            Expense(
                id: UUID(uuidString: "6F9619FF-8B86-D011-B42D-00C04FC964FF") ?? UUID(),
                title: "병원",
                money: Money(minorUnits: 12_000, currency: .krw),
                spentAt: .now,
                category: .health,
                note: "감기약과 진료비"
            )
        )
        let limits: [(SpendingCategory, Int)] = [(.food, 100_000), (.transport, 50_000), (.health, 50_000)]
        for (category, amount) in limits {
            context.insert(
                CategoryBudget(category: category, limit: Money(minorUnits: amount, currency: .krw))
            )
        }
    }

    private static func expenseWithReceipt() -> Expense {
        let expense = Expense(
            title: "장보기",
            money: Money(minorUnits: 32_000, currency: .krw),
            spentAt: .now,
            category: .food
        )
        let size = CGSize(width: 600, height: 1_800)
        expense.receipt = UIGraphicsImageRenderer(size: size).jpegData(withCompressionQuality: 0.6) { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 60), .foregroundColor: UIColor.black
            ]
            ("합계 32,000원" as NSString).draw(at: CGPoint(x: 60, y: 1_600), withAttributes: attributes)
        }
        return expense
    }

    private static func subscription(
        _ name: String,
        won amount: Int,
        startedMonthsAgo months: Int,
        category: SpendingCategory = .other
    ) -> RecurringSubscription {
        RecurringSubscription(
            name: name,
            money: Money(minorUnits: amount, currency: .krw),
            billingCycle: .monthly,
            startedAt: Calendar.current.date(byAdding: .month, value: -months, to: .now) ?? .now,
            nextRenewalAt: .now,
            category: category
        )
    }
}
#endif
