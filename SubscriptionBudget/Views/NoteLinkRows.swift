import SwiftUI

struct NoteLinkRows: View {
    let note: String

    var body: some View {
        ForEach(NoteLink.all(in: note)) { link in
            Link(destination: link.url) {
                Label {
                    VStack(alignment: .leading) {
                        Text(verbatim: "\(link.host) 열기")
                        if !link.path.isEmpty {
                            Text(verbatim: link.path)
                                .font(.footnote)
                                .foregroundStyle(Color.supporting)
                                .lineLimit(2)
                        }
                    }
                } icon: {
                    Image(systemName: "safari")
                }
            }
            .accessibilityHint("웹 브라우저에서 열어요")
        }
    }
}
