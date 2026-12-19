import SwiftUI
import XCTest
@testable import ReviewBar

final class EdgeNubTests: XCTestCase {
    // MARK: Tint

    func testRejectedWinsOverEverything() {
        let s = NubSummary.make(from: [.live, .inReview, .rejected])
        XCTAssertEqual(s.tint, .rejected)
        XCTAssertEqual(s.valueText, "1/3")
    }

    func testAllLiveIsGreen() {
        let s = NubSummary.make(from: [.live, .live])
        XCTAssertEqual(s.tint, .allLive)
        XCTAssertEqual(s.fraction, 1, accuracy: 0.0001)
    }

    func testInFlightKeepsIdentityYellow() {
        for status in [ReviewStatus.waiting, .inReview, .ready, .draft] {
            XCTAssertEqual(NubSummary.make(from: [.live, status]).tint, .identity, "\(status)")
        }
    }

    func testEmptyIsIdentityAndZero() {
        let s = NubSummary.make(from: [])
        XCTAssertEqual(s.tint, .identity)
        XCTAssertEqual(s.valueText, "0/0")
        XCTAssertEqual(s.fraction, 0)
    }

    func testTintColoursMatchSpec() {
        XCTAssertEqual(NubTint.identity.color, Color(hex: 0xFFD60A))
        XCTAssertEqual(NubTint.rejected.color, Color(hex: 0xFF453A))
        XCTAssertEqual(NubTint.allLive.color, Color(hex: 0x30D158))
    }

    func testZeroedKeepsSeparator() {
        XCTAssertEqual(NubSummary.zeroed("12/34"), "00/00")
    }

    // MARK: Dial presence

    func testDialRunningDetection() {
        XCTAssertTrue(DialPresence.isRunning(bundleIDs: ["com.example.a", DialPresence.dialBundleID, nil]))
        XCTAssertFalse(DialPresence.isRunning(bundleIDs: ["com.example.a", nil]))
        XCTAssertFalse(DialPresence.isRunning(bundleIDs: []))
    }

    func testVisibilityRule() {
        XCTAssertTrue(DialPresence.shouldShowNub(showEdgeTab: true, dialRunning: false))
        XCTAssertFalse(DialPresence.shouldShowNub(showEdgeTab: true, dialRunning: true))
        XCTAssertFalse(DialPresence.shouldShowNub(showEdgeTab: false, dialRunning: false))
    }

    // MARK: Hot zone

    func testHotZoneWhenCollapsed() {
        let e = NubMetrics.edgePoint
        XCTAssertTrue(NubMetrics.pointerHits(CGPoint(x: e.x - 3, y: e.y), open: false))
        XCTAssertTrue(NubMetrics.pointerHits(CGPoint(x: e.x - 6, y: e.y + 70), open: false))
        XCTAssertFalse(NubMetrics.pointerHits(CGPoint(x: e.x - 7, y: e.y), open: false))
        XCTAssertFalse(NubMetrics.pointerHits(CGPoint(x: e.x - 3, y: e.y + 71), open: false))
        XCTAssertFalse(NubMetrics.pointerHits(CGPoint(x: e.x + 1, y: e.y), open: false))
    }

    func testOpenSilhouetteHitsWithSlack() {
        let e = NubMetrics.edgePoint
        XCTAssertTrue(NubMetrics.pointerHits(CGPoint(x: e.x - 100, y: e.y), open: true))
        XCTAssertTrue(NubMetrics.pointerHits(CGPoint(x: e.x - 130, y: e.y), open: true))   // 124 * 1.08 = 133.9
        XCTAssertFalse(NubMetrics.pointerHits(CGPoint(x: e.x - 135, y: e.y), open: true))
        XCTAssertFalse(NubMetrics.pointerHits(CGPoint(x: e.x - 3, y: e.y + 140), open: false))
    }

    // MARK: Geometry

    func testGeometryInterpolation() {
        let c = BulgeGeometry.collapsed
        let o = BulgeGeometry.standard
        XCTAssertEqual(c.radius, 9)
        XCTAssertEqual(c.fillet, 12)
        XCTAssertEqual(o.radius, 124)
        XCTAssertEqual(o.fillet, 24)
        XCTAssertEqual(c.mixed(with: o, 0).radius, 9, accuracy: 0.0001)
        XCTAssertEqual(c.mixed(with: o, 1).radius, 124, accuracy: 0.0001)
        let mid = c.mixed(with: o, 0.5)
        XCTAssertEqual(mid.radius, 66.5, accuracy: 0.0001)
        XCTAssertEqual(mid.fillet, 18, accuracy: 0.0001)
        // Spring overshoot grows the radius but clamps the fillet.
        let over = c.mixed(with: o, 1.2)
        XCTAssertGreaterThan(over.radius, 124)
        XCTAssertEqual(over.fillet, 24, accuracy: 0.0001)
    }

    func testPanelPlacementDefaultsToThirtyPercent() {
        let frame = CGRect(x: 0, y: 0, width: 1000, height: 1000)
        let y30 = NubMetrics.panelOriginY(screenFrame: frame, verticalPosition: NubMetrics.defaultVerticalPosition)
        let y50 = NubMetrics.panelOriginY(screenFrame: frame, verticalPosition: 0.5)
        let y70 = NubMetrics.panelOriginY(screenFrame: frame, verticalPosition: 0.7)
        XCTAssertGreaterThan(y30, y50)
        XCTAssertGreaterThan(y50, y70)
        XCTAssertEqual(NubMetrics.panelOriginY(screenFrame: frame, verticalPosition: 0),
                       frame.maxY - 8 - NubMetrics.windowSize.height, accuracy: 0.0001)
    }

    // MARK: Preference

    @MainActor
    func testShowEdgeTabDefaultsTrueAndPersists() {
        let suite = UserDefaults(suiteName: "reviewbar.tests.edgetab")!
        suite.removePersistentDomain(forName: "reviewbar.tests.edgetab")
        let first = ReviewStore(defaults: suite, isDemoMode: true)
        XCTAssertTrue(first.showEdgeTab)
        first.showEdgeTab = false
        let second = ReviewStore(defaults: suite, isDemoMode: true)
        XCTAssertFalse(second.showEdgeTab)
        suite.removePersistentDomain(forName: "reviewbar.tests.edgetab")
    }
}
