import SwiftUI
import XCTest
@testable import ReviewBar

final class AppStatusTests: XCTestCase {
    func testStateToHumanLabelMapping() {
        let expectations: [(String, ReviewStatus, String)] = [
            ("WAITING_FOR_REVIEW", .waiting, "Waiting"),
            ("IN_REVIEW", .inReview, "In Review"),
            ("PENDING_DEVELOPER_RELEASE", .ready, "Ready"),
            ("PROCESSING_FOR_APP_STORE", .ready, "Ready"),
            ("READY_FOR_SALE", .live, "Live"),
            ("REJECTED", .rejected, "Rejected"),
            ("METADATA_REJECTED", .rejected, "Rejected"),
            ("DEVELOPER_REJECTED", .rejected, "Rejected"),
            ("PREPARE_FOR_SUBMISSION", .draft, "Draft")
        ]

        for (rawState, expectedStatus, expectedLabel) in expectations {
            let mapped = ReviewStatus.from(appStoreState: rawState)
            XCTAssertEqual(mapped, expectedStatus, "Unexpected mapping for \(rawState)")
            XCTAssertEqual(mapped?.label, expectedLabel, "Unexpected label for \(rawState)")
        }

        XCTAssertNil(ReviewStatus.from(appStoreState: "REPLACED_WITH_NEW_VERSION"))
        XCTAssertNil(ReviewStatus.from(appStoreState: "REMOVED_FROM_SALE"))
    }

    func testPopoverSortOrderMatchesRequiredPriority() {
        let now = Date()
        let unsorted: [AppReviewItem] = [
            makeItem(id: "live", name: "Alpha", status: .live, rawState: "READY_FOR_SALE", since: now),
            makeItem(id: "draft", name: "Beta", status: .draft, rawState: "PREPARE_FOR_SUBMISSION", since: now),
            makeItem(id: "ready", name: "Gamma", status: .ready, rawState: "PENDING_DEVELOPER_RELEASE", since: now),
            makeItem(id: "waiting", name: "Delta", status: .waiting, rawState: "WAITING_FOR_REVIEW", since: now),
            makeItem(id: "inReview", name: "Epsilon", status: .inReview, rawState: "IN_REVIEW", since: now),
            makeItem(id: "rejected", name: "Zeta", status: .rejected, rawState: "REJECTED", since: now)
        ]

        let sorted = AppReviewSorter.sort(unsorted)
        XCTAssertEqual(
            sorted.map(\.status),
            [.rejected, .inReview, .waiting, .ready, .draft, .live]
        )
    }

    func testVersionSelectorPrefersInFlightOverReadyForSale() {
        let older = Date(timeIntervalSince1970: 1_700_000_000)
        let newer = Date(timeIntervalSince1970: 1_700_100_000)

        let versions = [
            AppStoreVersionSnapshot(
                id: "v1",
                versionString: "1.0",
                rawState: "READY_FOR_SALE",
                createdDate: older,
                stateChangeDate: nil,
                releaseType: "AFTER_APPROVAL",
                platform: "IOS"
            ),
            AppStoreVersionSnapshot(
                id: "v2",
                versionString: "1.1",
                rawState: "IN_REVIEW",
                createdDate: newer,
                stateChangeDate: nil,
                releaseType: "MANUAL",
                platform: "IOS"
            )
        ]

        let selected = VersionSelector.selectMostRelevant(from: versions)
        XCTAssertEqual(selected?.id, "v2")
        XCTAssertEqual(selected?.status, .inReview)
    }

    func testVersionSelectorFallsBackToReadyForSaleWhenNoInFlightExists() {
        let older = Date(timeIntervalSince1970: 1_700_000_000)
        let newer = Date(timeIntervalSince1970: 1_700_100_000)

        let versions = [
            AppStoreVersionSnapshot(
                id: "v1",
                versionString: "1.0",
                rawState: "REPLACED_WITH_NEW_VERSION",
                createdDate: older,
                stateChangeDate: nil,
                releaseType: nil,
                platform: "IOS"
            ),
            AppStoreVersionSnapshot(
                id: "v2",
                versionString: "1.1",
                rawState: "READY_FOR_SALE",
                createdDate: newer,
                stateChangeDate: nil,
                releaseType: nil,
                platform: "IOS"
            )
        ]

        let selected = VersionSelector.selectMostRelevant(from: versions)
        XCTAssertEqual(selected?.id, "v2")
        XCTAssertEqual(selected?.status, .live)
    }

    func testMenuBarSummaryText() {
        let now = Date()

        let allLive = [makeItem(id: "1", name: "App", status: .live, rawState: "READY_FOR_SALE", since: now)]
        XCTAssertNil(MenuBarSummary.make(from: allLive).title)

        let oneWaiting = [makeItem(id: "1", name: "App", status: .waiting, rawState: "WAITING_FOR_REVIEW", since: now)]
        XCTAssertEqual(MenuBarSummary.make(from: oneWaiting).title, "Waiting")

        let oneInReview = [
            makeItem(id: "1", name: "App", status: .inReview, rawState: "IN_REVIEW", since: now),
            makeItem(id: "2", name: "Other", status: .waiting, rawState: "WAITING_FOR_REVIEW", since: now)
        ]
        XCTAssertEqual(MenuBarSummary.make(from: oneInReview).title, "1 in review")

        let oneRejected = [
            makeItem(id: "1", name: "App", status: .rejected, rawState: "REJECTED", since: now),
            makeItem(id: "2", name: "Other", status: .inReview, rawState: "IN_REVIEW", since: now)
        ]
        XCTAssertEqual(MenuBarSummary.make(from: oneRejected).title, "1 rejected")
    }

    func testGlassFallsBackToDarkWhenReduceTransparencyIsEnabled() {
        XCTAssertEqual(
            ResolvedAppearance.resolve(mode: .glass, systemColorScheme: .light, reduceTransparency: true),
            .dark
        )
        XCTAssertEqual(
            ResolvedAppearance.resolve(mode: .glass, systemColorScheme: .light, reduceTransparency: false),
            .glass
        )
        XCTAssertEqual(
            ResolvedAppearance.resolve(mode: .automatic, systemColorScheme: .light, reduceTransparency: false),
            .light
        )
        XCTAssertEqual(
            ResolvedAppearance.resolve(mode: .automatic, systemColorScheme: .dark, reduceTransparency: false),
            .dark
        )
    }

    func testPipelineStageToFractionMapping() {
        XCTAssertEqual(ReviewStatus.draft.pipelineFraction, 0.15, accuracy: 0.0001)
        XCTAssertEqual(ReviewStatus.waiting.pipelineFraction, 0.35, accuracy: 0.0001)
        XCTAssertEqual(ReviewStatus.inReview.pipelineFraction, 0.70, accuracy: 0.0001)
        XCTAssertEqual(ReviewStatus.ready.pipelineFraction, 0.90, accuracy: 0.0001)
        XCTAssertEqual(ReviewStatus.live.pipelineFraction, 1.00, accuracy: 0.0001)
        XCTAssertEqual(ReviewStatus.rejected.pipelineFraction, 1.00, accuracy: 0.0001)

        let rawExpectations: [(String, Double)] = [
            ("PREPARE_FOR_SUBMISSION", 0.15),
            ("WAITING_FOR_REVIEW", 0.35),
            ("IN_REVIEW", 0.70),
            ("PENDING_DEVELOPER_RELEASE", 0.90),
            ("PENDING_APPLE_RELEASE", 0.90),
            ("READY_FOR_SALE", 1.00),
            ("REJECTED", 1.00),
            ("METADATA_REJECTED", 1.00)
        ]

        for (rawState, expectedFraction) in rawExpectations {
            let status = ReviewStatus.from(appStoreState: rawState)
            XCTAssertNotNil(status, "Expected status for \(rawState)")
            XCTAssertEqual(status?.pipelineFraction ?? -1, expectedFraction, accuracy: 0.0001, "Unexpected fraction for \(rawState)")
        }
    }

    func testMostRecentlyChangedSelectsNewestTimestampForHero() {
        let now = Date(timeIntervalSince1970: 1_750_000_000)
        let items = [
            makeItem(id: "a", name: "OldRejected", status: .rejected, rawState: "REJECTED", since: now.addingTimeInterval(-3600)),
            makeItem(id: "b", name: "RecentReady", status: .ready, rawState: "PENDING_DEVELOPER_RELEASE", since: now.addingTimeInterval(-120)),
            makeItem(id: "c", name: "MidWaiting", status: .waiting, rawState: "WAITING_FOR_REVIEW", since: now.addingTimeInterval(-600))
        ]

        let hero = AppReviewSorter.mostRecentlyChanged(in: items)
        XCTAssertEqual(hero?.id, "b")
    }

    func testDemoDataContainsExpectedSortedApps() {
        let demoItems = DemoData.items(referenceDate: Date())
        XCTAssertEqual(demoItems.map(\.name), ["Orbit Notes", "Lumen", "Fjord", "Tallies", "Meridian", "Kite", "Basil"])
        XCTAssertEqual(demoItems.map(\.versionString), ["1.0", "1.6.5", "2.0", "1.1", "3.2.1", "1.4", "2.1.3"])
        XCTAssertEqual(demoItems.map(\.status), [.rejected, .inReview, .waiting, .ready, .live, .live, .live])
    }

    private func makeItem(
        id: String,
        name: String,
        status: ReviewStatus,
        rawState: String,
        since: Date
    ) -> AppReviewItem {
        AppReviewItem(
            id: id,
            name: name,
            bundleID: "com.example.\(id)",
            versionString: "1.0",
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
