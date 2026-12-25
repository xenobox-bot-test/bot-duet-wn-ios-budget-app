import SwiftUI

struct MonthPicker: View {
    @Environment(\.calendar) private var calendar
    @Binding var month: Date

    var body: some View {
        HStack {
            Button("이전 달", systemImage: "chevron.left") { move(by: -1) }
            Spacer()
            Text(month, format: .dateTime.year().month())
                .font(.headline)
            Spacer()
            Button("다음 달", systemImage: "chevron.right") { move(by: 1) }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
    }

    private func move(by value: Int) {
        guard
            let start = calendar.dateInterval(of: .month, for: month)?.start,
            let moved = calendar.date(byAdding: .month, value: value, to: start)
        else { return }
        month = moved
    }
}
