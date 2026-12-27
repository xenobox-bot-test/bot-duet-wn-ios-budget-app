import CoreTransferable
import UniformTypeIdentifiers

struct PaymentCalendarFile: Transferable {
    static let name = "payments.ics"
    static let contentType = UTType(filenameExtension: "ics") ?? .calendarEvent

    let makeText: @Sendable () -> String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: contentType) { Data($0.makeText().utf8) }
            .suggestedFileName { _ in name }
    }
}
