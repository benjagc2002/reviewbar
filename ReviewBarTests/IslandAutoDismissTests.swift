import XCTest
@testable import ReviewBar

final class IslandAutoDismissTests: XCTestCase {
    func testDefaultCountdownDismissesAtEightSeconds() {
        let t0 = Date(timeIntervalSince1970: 1_750_000_000)
        var logic = IslandAutoDismissLogic()

        logic.start(at: t0)
        XCTAssertTrue(logic.isActive)
        XCTAssertFalse(logic.isHovered)
        XCTAssertEqual(logic.timeUntilDismiss(at: t0) ?? -1, 8.0, accuracy: 0.0001)
        XCTAssertFalse(logic.shouldDismiss(at: t0.addingTimeInterval(7.9)))
        XCTAssertEqual(logic.timeUntilDismiss(at: t0.addingTimeInterval(3.0)) ?? -1, 5.0, accuracy: 0.0001)
        XCTAssertTrue(logic.shouldDismiss(at: t0.addingTimeInterval(8.0)))
        XCTAssertTrue(logic.shouldDismiss(at: t0.addingTimeInterval(12.0)))
    }

    func testHoverPausesAutoDismissIndefinitelyUntilUnhover() {
        let t0 = Date(timeIntervalSince1970: 1_750_000_000)
        var logic = IslandAutoDismissLogic(defaultDuration: 8.0, minimumResumeDuration: 1.5)

        logic.start(at: t0)
        // Hover after 3 seconds (5 seconds remain).
        logic.setHovered(true, at: t0.addingTimeInterval(3.0))

        XCTAssertTrue(logic.isHovered)
        XCTAssertNil(logic.timeUntilDismiss(at: t0.addingTimeInterval(3.0)))
        XCTAssertFalse(logic.shouldDismiss(at: t0.addingTimeInterval(60.0)))

        // Unhover at t = 20s: remaining 5 seconds should resume from t = 20s.
        let unhoverAt = t0.addingTimeInterval(20.0)
        logic.setHovered(false, at: unhoverAt)

        XCTAssertFalse(logic.isHovered)
        XCTAssertEqual(logic.timeUntilDismiss(at: unhoverAt) ?? -1, 5.0, accuracy: 0.0001)
        XCTAssertFalse(logic.shouldDismiss(at: unhoverAt.addingTimeInterval(4.9)))
        XCTAssertTrue(logic.shouldDismiss(at: unhoverAt.addingTimeInterval(5.0)))
    }

    func testUnhoverAppliesMinimumResumeGraceWhenNearlyExpired() {
        let t0 = Date(timeIntervalSince1970: 1_750_000_000)
        var logic = IslandAutoDismissLogic(defaultDuration: 8.0, minimumResumeDuration: 1.5)

        logic.start(at: t0)
        // Hover with only 0.4s left.
        logic.setHovered(true, at: t0.addingTimeInterval(7.6))
        XCTAssertFalse(logic.shouldDismiss(at: t0.addingTimeInterval(15.0)))

        // Unhover at t = 15s: should get 1.5s minimum grace before dismissing.
        let unhoverAt = t0.addingTimeInterval(15.0)
        logic.setHovered(false, at: unhoverAt)

        XCTAssertEqual(logic.timeUntilDismiss(at: unhoverAt) ?? -1, 1.5, accuracy: 0.0001)
        XCTAssertFalse(logic.shouldDismiss(at: unhoverAt.addingTimeInterval(1.0)))
        XCTAssertTrue(logic.shouldDismiss(at: unhoverAt.addingTimeInterval(1.5)))
    }

    func testMultipleHoverCyclesAccumulateElapsedTimeAccurately() {
        let t0 = Date(timeIntervalSince1970: 1_750_000_000)
        var logic = IslandAutoDismissLogic(defaultDuration: 8.0, minimumResumeDuration: 0.0)

        logic.start(at: t0)
        // 2s elapsed -> 6s left.
        logic.setHovered(true, at: t0.addingTimeInterval(2.0))
        // Paused for 5s, unhover at t = 7s.
        logic.setHovered(false, at: t0.addingTimeInterval(7.0))
        // 3s elapsed -> 3s left.
        logic.setHovered(true, at: t0.addingTimeInterval(10.0))
        // Paused for 10s, unhover at t = 20s.
        logic.setHovered(false, at: t0.addingTimeInterval(20.0))

        XCTAssertEqual(logic.timeUntilDismiss(at: t0.addingTimeInterval(20.0)) ?? -1, 3.0, accuracy: 0.0001)
        XCTAssertFalse(logic.shouldDismiss(at: t0.addingTimeInterval(22.9)))
        XCTAssertTrue(logic.shouldDismiss(at: t0.addingTimeInterval(23.0)))
    }

    func testManualDismissAndCustomDuration() {
        let t0 = Date(timeIntervalSince1970: 1_750_000_000)
        var logic = IslandAutoDismissLogic()

        logic.start(duration: IslandAutoDismissLogic.demoDuration, at: t0)
        XCTAssertEqual(logic.timeUntilDismiss(at: t0) ?? -1, 10.0, accuracy: 0.0001)
        XCTAssertFalse(logic.shouldDismiss(at: t0.addingTimeInterval(9.5)))
        XCTAssertTrue(logic.shouldDismiss(at: t0.addingTimeInterval(10.0)))

        logic.dismiss()
        XCTAssertFalse(logic.isActive)
        XCTAssertNil(logic.timeUntilDismiss(at: t0.addingTimeInterval(11.0)))
        XCTAssertFalse(logic.shouldDismiss(at: t0.addingTimeInterval(11.0)))
    }

    func testRestartingWhileHoveredResetsRemainingTimeWithoutFiring() {
        let t0 = Date(timeIntervalSince1970: 1_750_000_000)
        var logic = IslandAutoDismissLogic(defaultDuration: 8.0, minimumResumeDuration: 1.5)

        logic.start(at: t0)
        logic.setHovered(true, at: t0.addingTimeInterval(6.0))
        // New event arrives while cursor is still on the island.
        logic.start(at: t0.addingTimeInterval(7.0))

        XCTAssertTrue(logic.isHovered)
        XCTAssertNil(logic.timeUntilDismiss(at: t0.addingTimeInterval(30.0)))

        let unhoverAt = t0.addingTimeInterval(30.0)
        logic.setHovered(false, at: unhoverAt)
        XCTAssertEqual(logic.timeUntilDismiss(at: unhoverAt) ?? -1, 8.0, accuracy: 0.0001)
    }
}
