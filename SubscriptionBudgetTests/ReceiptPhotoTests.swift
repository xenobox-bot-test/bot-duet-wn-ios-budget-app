import XCTest
@testable import SubscriptionBudget

final class ReceiptPhotoTests: XCTestCase {
    func testALargePhotoIsShrunkAndKeepsItsShape() throws {
        let photo = try XCTUnwrap(ReceiptPhoto.shrunk(picture(width: 1_500, height: 6_000)))
        let image = try XCTUnwrap(UIImage(data: photo))
        XCTAssertEqual(image.size.height, 2_400, accuracy: 1)
        XCTAssertEqual(image.size.width, 600, accuracy: 1)
    }

    func testASmallPhotoIsNotEnlarged() throws {
        let photo = try XCTUnwrap(ReceiptPhoto.shrunk(picture(width: 300, height: 400)))
        let image = try XCTUnwrap(UIImage(data: photo))
        XCTAssertEqual(image.size, CGSize(width: 300, height: 400))
    }

    func testOtherFilesAreRefused() {
        XCTAssertNil(ReceiptPhoto.shrunk(Data("not a photo".utf8)))
    }

    func testScannedPagesAreJoinedIntoOnePhoto() throws {
        let sizes: [(CGFloat, CGFloat)] = [(1_000, 1_500), (500, 1_000)]
        let pages = try sizes.map { width, height in
            try XCTUnwrap(UIImage(data: picture(width: width, height: height)))
        }
        let photo = try XCTUnwrap(ReceiptPhoto.joined(pages))
        let image = try XCTUnwrap(UIImage(data: photo))
        XCTAssertEqual(image.size.height, 2_400, accuracy: 1)
        XCTAssertEqual(image.size.width, 686, accuracy: 1)
        XCTAssertNil(ReceiptPhoto.joined([]))
    }

    func testTheCameraIsExplainedBeforeItIsUsed() {
        let reason = Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") as? String
        XCTAssertFalse((reason ?? "").isEmpty)
    }

    private func picture(width: CGFloat, height: CGFloat) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).jpegData(
            withCompressionQuality: 0.8
        ) { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }
}
