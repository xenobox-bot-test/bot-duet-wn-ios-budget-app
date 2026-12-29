import SwiftUI

struct TagHint: View {
    let note: String

    var body: some View {
        if !note.isEmpty, NoteTags.tags(in: note).isEmpty {
            Text("#여행처럼 적으면 필터에서 모아 볼 수 있어요")
                .font(.footnote)
                .foregroundStyle(Color.supporting)
        }
    }
}
