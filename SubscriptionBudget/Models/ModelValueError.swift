import Foundation

enum ModelValueError: Error, Equatable {
    case unsupportedCurrency(String)
    case unsupportedBillingCycle(String)
    case unsupportedCategory(String)
}
