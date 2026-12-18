import XCTest
@testable import ReviewBar

final class StateChangeDetectorTests: XCTestCase {
    private let testSuiteName = "io.github.benjagc2002.reviewbar.tests.state"

    override func tearDown() {
        UserDefaults(suiteName: testSuiteName)?.removePersistentDomain(forName: testSuiteName)
        super.tearDown()
    }

    func testInitialBaselineEmitsNoNotifications() {
        let created = Date(timeIntervalSince1970: 1_750_000_000)
        let current = [
            makeItem(id: "app-1", name: "Lumen", version: "1.6.5", status: .waiting, rawState: "WAITING_FOR_REVIEW", since: created)
        ]

        let result = StateChangeDetector.detect(previous: [:], current: current, now: created.addingTimeInterval(60))

        XCTAssertTrue(result.events.isEmpty, "Initial observation should establish baseline without notifying")
        XCTAssertEqual(result.updatedStates["app-1"]?.status, .waiting)
        XCTAssertNil(result.updatedStates["app-1"]?.changedAt)
        XCTAssertEqual(result.enrichedItems.first?.statusSinceDate, created)
    }

    func testStatusTransitionEmitsNotificationAndRecordsChangeTimestamp() {
        let t0 = Date(timeIntervalSince1970: 1_750_000_000)
        let t1 = t0.addingTimeInterval(1800)

        let previous: [String: StoredAppState] = [
            "app-1": StoredAppState(
                rawState: "WAITING_FOR_REVIEW",
                status: .waiting,
                versionString: "1.6.5",
                changedAt: nil
            ),
            "app-2": StoredAppState(
                rawState: "READY_FOR_SALE",
                status: .live,
                versionString: "2.0",
                changedAt: nil
            )
        ]

        let current = [
            makeItem(id: "app-1", name: "Lumen", version: "1.6.5", status: .inReview, rawState: "IN_REVIEW", since: t0),
            makeItem(id: "app-2", name: "Fjord", version: "2.0", status: .live, rawState: "READY_FOR_SALE", since: t0)
        ]

        let result = StateChangeDetector.detect(previous: previous, current: current, now: t1)

        XCTAssertEqual(result.events.count, 1)
        let event = result.events[0]
        XCTAssertEqual(event.appID, "app-1")
        XCTAssertEqual(event.previousStatus, .waiting)
        XCTAssertEqual(event.newStatus, .inReview)
        XCTAssertEqual(event.notificationTitle, "Lumen 1.6.5")
        XCTAssertEqual(event.notificationBody, "Status changed from Waiting to In Review.")
        XCTAssertEqual(result.updatedStates["app-1"]?.changedAt, t1)

        let lumen = result.enrichedItems.first { $0.id == "app-1" }
        XCTAssertEqual(lumen?.statusSinceDate, t1, "Should display observed state change time when available")
    }

    func testUnchangedStatusEmitsNoNotificationAndPreservesObservedChangeDate() {
        let t0 = Date(timeIntervalSince1970: 1_750_000_000)
        let t1 = t0.addingTimeInterval(600)
        let t2 = t0.addingTimeInterval(1200)

        let previous: [String: StoredAppState] = [
            "app-1": StoredAppState(
                rawState: "IN_REVIEW",
                status: .inReview,
                versionString: "1.6.5",
                changedAt: t1
            )
        ]

        let current = [
            makeItem(id: "app-1", name: "Lumen", version: "1.6.5", status: .inReview, rawState: "IN_REVIEW", since: t0)
        ]

        let result = StateChangeDetector.detect(previous: previous, current: current, now: t2)

        XCTAssertTrue(result.events.isEmpty)
        XCTAssertEqual(result.updatedStates["app-1"]?.changedAt, t1)
        XCTAssertEqual(result.enrichedItems.first?.statusSinceDate, t1)
    }

    func testRawStateWithinSameStatusBucketDoesNotDoubleNotify() {
        let t0 = Date(timeIntervalSince1970: 1_750_000_000)
        let previous: [String: StoredAppState] = [
            "app-1": StoredAppState(
                rawState: "REJECTED",
                status: .rejected,
                versionString: "1.0",
                changedAt: t0
            )
        ]

        let current = [
            makeItem(id: "app-1", name: "Orbit Notes", version: "1.0", status: .rejected, rawState: "METADATA_REJECTED", since: t0)
        ]

        let result = StateChangeDetector.detect(previous: previous, current: current, now: t0.addingTimeInterval(300))
        XCTAssertTrue(result.events.isEmpty)
    }

    func testStatePersistenceRoundTripStoresOnlyStates() {
        let persistence = StatePersistence(suiteName: testSuiteName, storageKey: "test.states")
        let timestamp = Date(timeIntervalSince1970: 1_750_000_000)
        let states: [String: StoredAppState] = [
            "app-1": StoredAppState(rawState: "IN_REVIEW", status: .inReview, versionString: "1.6.5", changedAt: timestamp)
        ]

        persistence.save(states)
        let loaded = persistence.load()
        XCTAssertEqual(loaded, states)

        persistence.clear()
        XCTAssertTrue(persistence.load().isEmpty)
    }

    private func makeItem(
        id: String,
        name: String,
        version: String,
        status: ReviewStatus,
        rawState: String,
        since: Date
    ) -> AppReviewItem {
        AppReviewItem(
            id: id,
            name: name,
            bundleID: "com.example.\(id)",
            versionString: version,
            rawState: rawState,
            status: status,
            platform: "IOS",
            releaseType: "AFTER_APPROVAL",
            statusSinceDate: since,
            hasLiveVersion: status == .live,
            iconURL: nil
        )
    }
}
