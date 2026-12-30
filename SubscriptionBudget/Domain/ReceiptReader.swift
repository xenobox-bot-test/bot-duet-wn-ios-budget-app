import Foundation
import Vision

enum ReceiptReader {
    static func total(in photo: Data) -> Money? {
        (try? pieces(in: photo)).flatMap { ReceiptTotal.money(in: $0) }
    }

    static func pieces(in photo: Data) throws -> [ReceiptPiece] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["ko-KR", "en-US"]
        request.usesLanguageCorrection = false
        request.minimumTextHeight = 0.005
        try VNImageRequestHandler(data: photo).perform([request])
        return (request.results ?? []).compactMap { observation in
            observation.topCandidates(1).first.map {
                ReceiptPiece(text: $0.string, box: observation.boundingBox)
            }
        }
    }
}
