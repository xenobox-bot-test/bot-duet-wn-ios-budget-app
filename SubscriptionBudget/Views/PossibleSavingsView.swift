import SwiftData
import SwiftUI

struct PossibleSavingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Query private var subscriptions: [RecurringSubscription]
    @State private var chosen: Set<UUID> = []
    @State private var isAskingToPause = false
    @State private var errorMessage: String?

    var body: some View {
        List {
            Section {
                switch savings {
                case .success(let savings?):
                    Text("한 달에 \(savings.monthly.formattedList(locale: locale)) 아껴요")
                        .font(.headline)
                    Text("1년이면 \(savings.yearly.formattedList(locale: locale)) 아껴요")
                case .success(nil):
                    Text("끊을까 하는 구독을 골라 보세요")
                        .foregroundStyle(Color.supporting)
                case .failure:
                    Text("합계를 계산할 수 없어요")
                        .foregroundStyle(Color.warning)
                }
            }
            Section {
                ForEach(active) { subscription in
                    Button {
                        chosen.formSymmetricDifference([subscription.id])
                    } label: {
                        row(subscription)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isChosen(subscription) ? .isSelected : [])
                }
            } footer: {
                Text("여기서 골라도 구독은 그대로 있어요.")
                    .foregroundStyle(Color.supporting)
            }
            if !chosenSubscriptions.isEmpty {
                Section {
                    ForEach(chosenSubscriptions) { subscription in
                        ForEach(NoteLink.all(in: subscription.note)) { link in
                            Link(destination: link.url) {
                                Label("\(subscription.name): \(link.host) 열기", systemImage: "safari")
                            }
                            .accessibilityHint("메모에 적은 주소를 웹 브라우저에서 열어요")
                        }
                    }
                    Button("해지한 구독 \(chosenSubscriptions.count)개를 중지로 바꾸기") {
                        isAskingToPause = true
                    }
                    if let errorMessage {
                        Text(errorMessage)
                            .foregroundStyle(Color.warning)
                    }
                } footer: {
                    Text("구독 메모에 해지 페이지 주소를 적어 두면 여기서 바로 열 수 있어요.")
                        .foregroundStyle(Color.supporting)
                }
            }
        }
        .alert("구독 \(chosenSubscriptions.count)개를 중지로 바꿀까요?", isPresented: $isAskingToPause) {
            Button("취소", role: .cancel) {}
            Button("바꾸기", action: pauseChosen)
        } message: {
            Text("이 앱의 기록만 바뀌어요. 실제 해지는 각 서비스에서 해야 해요.")
        }
        .navigationTitle("아낄 돈 보기")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var active: [RecurringSubscription] {
        RecurringSubscription.mostExpensiveFirst(subscriptions.filter(\.isActive))
    }

    private var chosenSubscriptions: [RecurringSubscription] {
        active.filter(isChosen)
    }

    private func pauseChosen() {
        do {
            try SubscriptionStore(context: modelContext).pause(chosenSubscriptions, calendar: calendar)
            chosen = []
            errorMessage = nil
        } catch {
            errorMessage = "중지하지 못했어요"
        }
    }

    private var savings: Result<PossibleSavings?, Error> {
        Result { try PossibleSavings(charges: chosenSubscriptions.map { try $0.charge() }) }
    }

    private func isChosen(_ subscription: RecurringSubscription) -> Bool {
        chosen.contains(subscription.id)
    }

    private func row(_ subscription: RecurringSubscription) -> some View {
        AdaptiveRow {
            Image(systemName: isChosen(subscription) ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(isChosen(subscription) ? Color.accentColor : Color.supporting)
                .accessibilityHidden(true)
            Text(subscription.name)
        } trailing: {
            Text("1년 \(yearlyCost(of: subscription))")
                .foregroundStyle(Color.supporting)
        }
        .contentShape(Rectangle())
    }

    private func yearlyCost(of subscription: RecurringSubscription) -> String {
        (try? subscription.charge().yearlyCost().formatted(locale: locale)) ?? "금액 확인 필요"
    }
}
