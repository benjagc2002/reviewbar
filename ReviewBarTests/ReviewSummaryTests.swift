import SwiftUI
import XCTest
@testable import ReviewBar

final class ReviewSummaryTests: XCTestCase {
    func testRejectedWinsOverEverything() {
        let s = ReviewSummary.make(from: [.live, .inReview, .rejected])
        XCTAssertEqual(s.tint, .rejected)
        XCTAssertEqual(s.valueText, "1/3")
        XCTAssertTrue(s.needsAttention)
        XCTAssertEqual(s.rejected, 1)
        XCTAssertEqual(s.inReview, 1)
    }

    func testAllLiveIsGreen() {
        let s = ReviewSummary.make(from: [.live, .live])
        XCTAssertEqual(s.tint, .allLive)
        XCTAssertEqual(s.fraction, 1, accuracy: 0.0001)
        XCTAssertFalse(s.needsAttention)
    }

    func testInFlightKeepsIdentityYellow() {
        for status in [ReviewStatus.waiting, .inReview, .ready, .draft] {
            XCTAssertEqual(ReviewSummary.make(from: [.live, status]).tint, .identity, "\(status)")
        }
    }

    func testEmptyIsIdentityAndZero() {
        let s = ReviewSummary.make(from: [])
        XCTAssertEqual(s.tint, .identity)
        XCTAssertEqual(s.valueText, "0/0")
        XCTAssertEqual(s.fraction, 0)
    }

    func testTintColoursMatchSpec() {
        XCTAssertEqual(ReviewTint.identity.color, Color(hex: 0xFFD60A))
        XCTAssertEqual(ReviewTint.rejected.color, Color(hex: 0xFF453A))
        XCTAssertEqual(ReviewTint.allLive.color, Color(hex: 0x30D158))
        XCTAssertEqual(ReviewSummary.brandYellow, Color(hex: 0xFFD60A))
    }
}
