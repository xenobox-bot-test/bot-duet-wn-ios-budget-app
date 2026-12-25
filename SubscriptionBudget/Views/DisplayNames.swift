import Foundation

extension BillingCycle {
    var displayName: String {
        switch self {
        case .monthly: "매월"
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

extension ActivityFilter {
    var displayName: String {
        switch self {
        case .all: "전체"
        case .active: "사용 중"
        case .paused: "중지됨"
        }
    }
}
