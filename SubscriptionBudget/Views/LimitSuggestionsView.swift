import SwiftData
import SwiftUI

struct LimitSuggestionsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @State private var suggestions: [LimitSuggestion]?
    @State private var skipped: Set<SpendingCategory> = []
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(suggestions ?? []) { suggestion in
                        Button {
                            skipped.formSymmetricDifference([suggestion.category])
                        } label: {
                            row(suggestion)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isChosen(suggestion) ? .isSelected : [])
                    }
                    if let suggestions, suggestions.isEmpty {
                        Text("지난 석 달에 쓴 돈이 없어서 정할 한도가 없어요")
                            .foregroundStyle(Color.supporting)
                    }
                    if let errorMessage {
                        Text(errorMessage)
                            .foregroundStyle(Color.warning)
                    }
                } header: {
                    Text("최근 석 달 안의 월평균을 올림한 금액이에요")
                        .foregroundStyle(Color.supporting)
                }
            }
            .onAppear(perform: load)
            .navigationTitle("한도 정하기")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("정하기", action: save)
                        .disabled(chosen.isEmpty)
                }
            }
        }
    }

    private var chosen: [LimitSuggestion] {
        (suggestions ?? []).filter(isChosen)
    }

    private func isChosen(_ suggestion: LimitSuggestion) -> Bool {
        !skipped.contains(suggestion.category)
    }

    private func row(_ suggestion: LimitSuggestion) -> some View {
        AdaptiveRow {
            Image(systemName: isChosen(suggestion) ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(isChosen(suggestion) ? Color.accentColor : Color.supporting)
                .accessibilityHidden(true)
            Text(suggestion.category.displayName)
        } trailing: {
            Text(suggestion.limit.formatted(locale: locale))
        }
        .contentShape(Rectangle())
    }

    private func load() {
        guard suggestions == nil else { return }
        do {
            suggestions = try BudgetStore(context: modelContext).limitSuggestions(calendar: calendar)
        } catch {
            errorMessage = "쓴 돈을 계산할 수 없어요"
        }
    }

    private func save() {
        do {
            try BudgetStore(context: modelContext).setLimits(chosen, calendar: calendar)
            dismiss()
        } catch {
            errorMessage = "저장하지 못했어요"
        }
    }
}
