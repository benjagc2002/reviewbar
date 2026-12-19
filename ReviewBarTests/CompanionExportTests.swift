import XCTest
@testable import ReviewBar

final class CompanionExportTests: XCTestCase {
    func testWritesNamesVersionsAndStatusesOnly() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("status.json")
        let item = AppReviewItem(id: "1234567890", name: "Sample", bundleID: "com.example.sample", versionString: "1.2",
                                 rawState: "IN_REVIEW", status: .inReview, platform: "IOS", releaseType: nil,
                                 statusSinceDate: Date(timeIntervalSince1970: 0), hasLiveVersion: true)
        try CompanionExport(fileURL: url).write([item], now: Date(timeIntervalSince1970: 10))
        let text = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(text.contains("\"inReview\""))
        XCTAssertTrue(text.contains("\"In Review\""))
        XCTAssertTrue(text.contains("\"Sample\""))
        XCTAssertFalse(text.contains("1234567890"), "no App Store Connect IDs")
        XCTAssertFalse(text.contains("com.example.sample"), "no bundle IDs")
    }
}
