import Foundation

extension BillingCycle {
    var displayName: String {
        switch self {
        case .monthly: "매월"
        case .quarterly: "3개월마다"
        case .halfYearly: "6개월마다"
        case .yearly: "매년"
        }
    }
}

extension SpendingCategory {
    var displayName: String {
        switch self {
        case .food: "식비"
        case .housing: "주거"
        case .transport: "교통"
        case .entertainment: "여가"
        case .productivity: "업무"
        case .health: "건강"
        case .other: "기타"
        }
    }
}

extension BudgetScope {
    var displayName: String {
        switch self {
        case .total: "전체"
        case .category(let category): category.displayName
        }
    }
}

extension ReminderTiming {
    var displayName: String {
        switch self {
        case .sameDay: "결제일 당일"
        case .oneDayBefore: "하루 전"
        case .threeDaysBefore: "3일 전"
        case .oneWeekBefore: "일주일 전"
        }
    }
}

extension SubscriptionDraftError {
    var message: String {
        switch self {
        case .emptyName: "이름을 입력해 주세요"
        case .invalidAmount: "금액을 확인해 주세요"
        case .renewalBeforeStart: "다음 결제일은 시작일보다 빠를 수 없어요"
        }
    }
}

extension ExpenseDraftError {
    var message: String {
        switch self {
        case .emptyTitle: "내용을 입력해 주세요"
        case .invalidAmount: "금액을 확인해 주세요"
        }
    }
}

extension SpendingShare {
    var displayText: String {
        let whole = currency.map(\.rawValue) ?? "전체"
        return percent == 0 ? "\(whole)의 1% 미만" : "\(whole)의 \(percent)%"
    }
}

extension ActivityFilter {
    var displayName: String {
        switch self {
        case .all: "전체"
        case .active: "사용 중"
        case .paused: "중지됨"
        }
    }
}

extension RecordPeriod {
    var displayName: String {
        switch self {
        case .all: "모든 기간"
        case .lastSevenDays: "최근 7일"
        case .thisMonth: "이번 달"
        case .lastMonth: "지난달"
        case .lastThreeMonths: "최근 3개월"
        case .thisYear: "올해"
        case .lastYear: "작년"
        }
    }
}

extension SubscriptionOrder {
    var displayName: String {
        switch self {
        case .nextPayment: "결제일 순"
        case .yearlyCost: "비용 큰 순"
        }
    }
}

extension ExpenseOrder {
    var displayName: String {
        switch self {
        case .newest: "최근 순"
        case .daily: "날짜별 합계"
        case .titles: "내용별 합계"
        case .largest: "금액 큰 순"
        }
    }
}

extension ImportProblem {
    var message: String {
        switch self {
        case .tooManyFields: "칸이 첫 줄보다 많아요. 쉼표가 든 글은 따옴표로 묶어 주세요"
        case .invalidDate(let text): "날짜를 읽을 수 없어요: \(Self.quoted(text))"
        case .emptyTitle: "내용이 비어 있어요"
        case .emptyName: "이름이 비어 있어요"
        case .unknownCategory(let text): "없는 분류예요: \(Self.quoted(text))"
        case .unknownCurrency(let text): "지원하지 않는 통화예요: \(Self.quoted(text))"
        case .invalidAmount(let text): "금액을 읽을 수 없어요: \(Self.quoted(text))"
        case .unknownCycle(let text): "결제 주기를 읽을 수 없어요: \(Self.quoted(text))"
        case .unknownActivity(let text): "사용 중인지 읽을 수 없어요: \(Self.quoted(text))"
        case .renewalBeforeStart: "다음 결제일이 시작일보다 빨라요"
        case .invalidDetail(let column, let text): "\(column) 칸을 읽을 수 없어요: \(Self.quoted(text))"
        }
    }

    private static func quoted(_ text: String) -> String {
        text.isEmpty ? "빈칸" : "'\(text.prefix(40))'"
    }
}

enum ImportFailure {
    static func message(for error: Error) -> String {
        switch error {
        case CSVError.notUTF8:
            "글자를 읽을 수 없어요. 파일을 CSV UTF-8 형식으로 저장해 주세요."
        case CSVError.unclosedQuote(let row):
            "\(row)행에서 연 따옴표가 닫히지 않아 읽을 수 없어요."
        case ImportError.missingColumns(let names):
            "이 화면에서 내보낸 파일이 아니에요. 첫 줄에 \(names.joined(separator: ", ")) 칸이 있어야 해요."
        case ImportError.tooLarge(let limit):
            "\(limit / 1_000_000)MB보다 큰 파일은 가져올 수 없어요."
        case BackupError.notABackup:
            "이 앱에서 만든 백업 파일이 아니에요."
        case BackupError.fromANewerApp:
            "더 새로운 앱에서 만든 백업이에요. 앱을 업데이트한 뒤 다시 골라 주세요."
        case BackupError.damaged:
            "백업 파일이 망가져서 읽을 수 없어요. 아무것도 바꾸지 않았어요."
        default:
            "파일을 읽지 못했어요."
        }
    }
}

extension Backup {
    var contents: String {
        [
            expenses.isEmpty ? nil : "지출 \(expenses.count)건",
            subscriptions.isEmpty ? nil : "구독 \(subscriptions.count)개",
            budgets.isEmpty ? nil : "예산 \(budgets.count)개",
            settings.isEmpty ? nil : "수입과 환율 설정"
        ]
        .compactMap { $0 }
        .joined(separator: ", ")
    }
}
