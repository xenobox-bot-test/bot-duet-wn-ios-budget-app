import CoreTransferable
import Foundation
import SwiftData
import UniformTypeIdentifiers

struct BackupFile: Transferable {
    let container: ModelContainer
    let timeZone: TimeZone

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .json) { file in
            SentTransferredFile(try await file.write(on: .now))
        }
    }

    func write(on day: Date, in folder: URL = .temporaryDirectory) async throws -> URL {
        let backup = try await records()
        let url = folder.appending(path: name(on: day))
        try backup.data().write(to: url, options: .atomic)
        return url
    }

    @MainActor
    private func records() throws -> Backup {
        try BackupStore(context: container.mainContext, defaults: .app).backup()
    }

    private func name(on day: Date) -> String {
        let style = Date.ISO8601FormatStyle(timeZone: timeZone).year().month().day()
        return "가계부 백업 \(day.formatted(style)).json"
    }
}
