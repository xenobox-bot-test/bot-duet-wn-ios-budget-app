import SwiftUI

struct RefundRow: View {
    @Environment(\.locale) private var locale
    @Binding var draft: ExpenseDraft
    @State private var isAsking = false
    @State private var refund = ""
    @State private var isRejected = false

    var body: some View {
        Button("환불받은 금액 빼기") {
            refund = ""
            isAsking = true
        }
        .alert("환불받은 금액 빼기", isPresented: $isAsking) {
            TextField("환불받은 금액", text: $refund)
                .keyboardType(draft.currency.fractionDigits == 0 ? .numberPad : .decimalPad)
            Button("취소", role: .cancel) {}
            Button("빼기") {
                isRejected = !draft.takeOffRefund(refund, locale: locale)
            }
        } message: {
            Text("이 지출의 금액에서 빼고 메모에 남겨요.")
        }
        if isRejected {
            Text("쓴 금액보다 적게 적어 주세요. 모두 환불받았으면 이 지출을 지워 주세요.")
                .font(.footnote)
                .foregroundStyle(Color.warning)
        }
    }
}
