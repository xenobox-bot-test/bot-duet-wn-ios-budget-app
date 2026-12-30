import SwiftUI

struct DayRangeView: View {
    @Environment(\.dismiss) private var dismiss
    @State var days: DayRange
    let apply: (DayRange) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("첫날", selection: $days.first, displayedComponents: .date)
                    DatePicker("마지막 날", selection: $days.last, in: days.first..., displayedComponents: .date)
                } footer: {
                    Text("두 날을 모두 넣어서 찾아요.")
                        .foregroundStyle(Color.supporting)
                }
            }
            .navigationTitle("기간 고르기")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("찾기") {
                        apply(days)
                        dismiss()
                    }
                }
            }
        }
    }
}
