import CoreTransferable
import UniformTypeIdentifiers

struct CSVFile: Transferable {
    let name: String
    let makeDocument: @Sendable () -> CSVDocument

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { $0.makeDocument().data }
            .suggestedFileName { $0.name }
    }
}
