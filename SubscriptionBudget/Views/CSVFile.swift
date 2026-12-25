import CoreTransferable
import UniformTypeIdentifiers

struct CSVFile: Transferable {
    let name: String
    let document: CSVDocument

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { $0.document.data }
            .suggestedFileName { $0.name }
    }
}
