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
