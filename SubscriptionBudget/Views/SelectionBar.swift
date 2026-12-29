import SwiftUI

struct SelectionBar: View {
    let count: Int
    let total: String?
    let changeCategory: (SpendingCategory) -> Void
    let delete: () -> Void

    var body: some View {
        AdaptiveRow {
            VStack(alignment: .leading, spacing: 0) {
                Text(count == 0 ? "지출을 골라 주세요" : "\(count)건 골랐어요")
                if let total {
                    Text(total)
                        .font(.subheadline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
            }
        } trailing: {
            HStack(spacing: 20) {
                Menu {
                    ForEach(SpendingCategory.allCases, id: \.self) { category in
                        Button(category.displayName) { changeCategory(category) }
                    }
                } label: {
                    label("분류")
                }
                .accessibilityLabel("분류 바꾸기")
                Button(action: delete) {
                    label("삭제")
                        .foregroundStyle(count == 0 ? Color.supporting : Color.warning)
                }
                .accessibilityLabel("고른 지출 삭제")
            }
            .disabled(count == 0)
        }
        .padding(.horizontal)
        .padding(.vertical, 4)
        .background(Color(uiColor: .secondarySystemBackground))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("selection-bar")
    }

    private func label(_ title: String) -> some View {
        Text(title)
            .bold()
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
    }
}
