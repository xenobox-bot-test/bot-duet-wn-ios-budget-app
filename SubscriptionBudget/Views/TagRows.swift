import SwiftUI

struct TagRows: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Binding var note: String

    let recent: [String]

    var body: some View {
        let tags = NoteTags.suggestions(for: note, from: recent)
        if !tags.isEmpty {
            if dynamicTypeSize.isAccessibilitySize {
                ForEach(tags.prefix(3), id: \.self, content: button)
            } else {
                ScrollView(.horizontal) {
                    HStack {
                        ForEach(tags, id: \.self) { tag in
                            button(tag)
                                .buttonStyle(.bordered)
                                .frame(minHeight: 44)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        } else if !note.isEmpty, NoteTags.tags(in: note).isEmpty {
            Text("#여행처럼 적으면 필터에서 모아 볼 수 있어요")
                .font(.footnote)
                .foregroundStyle(Color.supporting)
        }
    }

    private func button(_ tag: String) -> some View {
        Button(tag) {
            note = NoteTags.adding(tag, to: note, known: recent)
        }
        .accessibilityHint("메모에 태그를 넣어요")
    }
}
