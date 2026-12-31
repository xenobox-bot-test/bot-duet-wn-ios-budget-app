import SwiftUI
import UniformTypeIdentifiers

enum ImportKind {
    case expenses
    case subscriptions
    case backup

    var testVariable: String {
        switch self {
        case .expenses: "UITEST_IMPORT_CSV"
        case .subscriptions: "UITEST_IMPORT_SUBSCRIPTIONS_CSV"
        case .backup: "UITEST_BACKUP"
        }
    }

    var contentTypes: [UTType] {
        switch self {
        case .expenses, .subscriptions: [.commaSeparatedText, .plainText]
        case .backup: [.json]
        }
    }
}

extension View {
    func recordImporter(
        _ kind: ImportKind,
        isPresented: Binding<Bool>,
        errorMessage: Binding<String?>,
        open: @escaping @MainActor (URL) async throws -> Void
    ) -> some View {
        modifier(
            RecordImporter(
                kind: kind,
                isPresented: isPresented,
                errorMessage: errorMessage,
                open: open
            )
        )
    }
}

private struct RecordImporter: ViewModifier {
    let kind: ImportKind
    @Binding var isPresented: Bool
    @Binding var errorMessage: String?
    let open: @MainActor (URL) async throws -> Void

    func body(content: Content) -> some View {
        content
            .fileImporter(
                isPresented: Binding(
                    get: { isPresented && testFile == nil },
                    set: { isPresented = $0 }
                ),
                allowedContentTypes: kind.contentTypes
            ) { result in
                switch result {
                case .success(let url): read(url)
                case .failure(let error): errorMessage = ImportFailure.message(for: error)
                }
            }
            .onChange(of: isPresented) {
                guard isPresented, let testFile else { return }
                isPresented = false
                read(testFile)
            }
    }

    private var testFile: URL? {
        #if DEBUG
        UITestSeed.importFile(for: kind)
        #else
        nil
        #endif
    }

    private func read(_ url: URL) {
        Task {
            do {
                try await open(url)
            } catch {
                errorMessage = ImportFailure.message(for: error)
            }
        }
    }
}
