import SwiftUI

struct TagSelectionMenu: View {
    let count: Int
    let recent: [String]
    let attach: (String) -> Void
    @State private var isAsking = false
    @State private var text = ""

    var body: some View {
        Menu {
            ForEach(recent.prefix(6), id: \.self) { tag in
                Button(tag) { attach(tag) }
            }
            Button("새 태그", systemImage: "plus") {
                text = ""
                isAsking = true
            }
        } label: {
            Label("태그 붙이기", systemImage: "number")
        }
        .disabled(count == 0)
        .alert("지출 \(count)건에 태그 붙이기", isPresented: $isAsking) {
            TextField("여행", text: $text)
            Button("취소", role: .cancel) {}
            Button("붙이기") {
                if let tag = NoteTags.tag(named: text) { attach(tag) }
            }
        } message: {
            Text("메모 끝에 #태그로 적혀요. 필터에서 모아 볼 수 있어요.")
        }
    }
}
