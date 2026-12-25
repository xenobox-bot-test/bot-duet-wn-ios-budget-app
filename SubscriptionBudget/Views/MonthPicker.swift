import SwiftUI

struct MonthPicker: View {
    @Environment(\.calendar) private var calendar
    @Binding var month: Date

    var body: some View {
        HStack {
            button("이전 달", systemImage: "chevron.left", months: -1)
            Spacer()
            Text(month, format: .dateTime.year().month())
                .font(.headline)
            Spacer()
            button("다음 달", systemImage: "chevron.right", months: 1)
        }
        .buttonStyle(.borderless)
    }

    private func button(_ title: String, systemImage: String, months: Int) -> some View {
        Button {
            move(by: months)
        } label: {
            Label(title, systemImage: systemImage)
                .labelStyle(.iconOnly)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
    }

    private func move(by value: Int) {
        guard
            let start = calendar.dateInterval(of: .month, for: month)?.start,
            let moved = calendar.date(byAdding: .month, value: value, to: start)
        else { return }
        month = moved
    }
}
