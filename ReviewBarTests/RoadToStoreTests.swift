import XCTest
@testable import ReviewBar

final class RoadToStoreTests: XCTestCase {
    func testStatusToStageMapping() {
        XCTAssertEqual(StoreStage.stage(for: .waiting), .submitted)
        XCTAssertEqual(StoreStage.stage(for: .inReview), .inReview)
        XCTAssertEqual(StoreStage.stage(for: .rejected), .inReview)
        XCTAssertEqual(StoreStage.stage(for: .ready), .ready)
        XCTAssertEqual(StoreStage.stage(for: .live), .onSale)
        XCTAssertNil(StoreStage.stage(for: .draft))
    }

    func testPositionsIncreaseAndStayInsideTrack() {
        let positions = StoreStage.allCases.map(\.position)
        XCTAssertEqual(positions, positions.sorted())
        XCTAssertEqual(positions.first ?? -1, 0.125, accuracy: 0.0001)
        XCTAssertEqual(positions.last ?? -1, 0.875, accuracy: 0.0001)
    }

    func testRowsExcludeLiveAndDraftAndPutRejectedFirst() {
        let items = DemoData.items(referenceDate: Date())
        let rows = RoadToStore.rows(from: items)
        XCTAssertEqual(rows.map(\.name), ["Orbit Notes", "Tallies", "Lumen", "Fjord"])
        XCTAssertEqual(rows.first?.status, .rejected)
        XCTAssertEqual(rows.first?.stage, .inReview)
    }

    func testRowsAreCapped() {
        let base = DemoData.items(referenceDate: Date()).first { $0.status == .waiting }!
        let many = (0..<9).map { index in
            AppReviewItem(
                id: "x\(index)", name: "A\(index)", bundleID: "b\(index)", versionString: "1.0",
                rawState: base.rawState, status: .waiting, platform: nil, releaseType: nil,
                statusSinceDate: Date(), hasLiveVersion: false, iconURL: nil
            )
        }
        XCTAssertEqual(RoadToStore.rows(from: many).count, RoadToStore.maxRows)
    }

    func testLabelFlipsPastSeventyPercent() {
        let early = TrackRow(id: "a", name: "A", versionString: "1", status: .ready, stage: .ready, since: nil)
        let late = TrackRow(id: "b", name: "B", versionString: "1", status: .live, stage: .onSale, since: nil)
        XCTAssertFalse(early.labelOnLeft)
        XCTAssertTrue(late.labelOnLeft)
    }

    func testDestinationFallsBackToAppsPage() {
        let item = DemoData.items(referenceDate: Date()).first!
        XCTAssertEqual(RoadToStore.destination(for: item), item.appStoreConnectURL)
    }
}
