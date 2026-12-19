import SwiftUI
import XCTest
@testable import ReviewBar

final class EdgeKitTests: XCTestCase {
    private let frame = CGRect(x: 0, y: 0, width: 1600, height: 1000)

    private func screen(notch: EdgeNotch? = nil, dock: EdgeDock = EdgeDock(), visible: CGRect? = nil) -> EdgeScreen {
        EdgeScreen(frame: frame, visibleFrame: visible ?? CGRect(x: 0, y: 80, width: 1600, height: 880), notch: notch, dock: dock)
    }

    /// No Dock, no menu bar: corners sit exactly on the screen corners.
    private var bare: EdgeScreen { EdgeScreen(frame: frame) }

    private func layout(_ placement: EdgePlacement, _ size: EdgeSize = .medium, _ s: EdgeScreen? = nil) -> EdgeLayout {
        EdgeLayout.make(placement: placement, size: size, screen: s ?? screen())
    }

    // MARK: Placement geometry

    func testNotchOnNotchedScreenHugsTheHardware() {
        let l = layout(.notch, .medium, screen(notch: EdgeNotch(width: 200, height: 32)))
        XCTAssertEqual(l.origin, CGPoint(x: 800, y: 1000))
        XCTAssertEqual(l.collapsed.along, 212, accuracy: 0.01)    // notch + 2 × 6 pt fillet
        XCTAssertEqual(l.collapsed.depth, 36, accuracy: 0.01)     // notch height + a 4 pt lip
        XCTAssertEqual(l.openRect, CGRect(x: 610, y: 850, width: 380, height: 150))
        XCTAssertEqual(l.collapsedRect.midX, 800, accuracy: 0.01)
        XCTAssertEqual(l.collapsedRect.maxY, 1000, accuracy: 0.01)
    }

    func testNotchWithoutHardwareDrawsAPill() {
        let l = layout(.notch)
        XCTAssertEqual(l.collapsed.along, 160)
        XCTAssertEqual(l.collapsed.depth, 12)
        XCTAssertEqual(l.collapsedRect.maxY, 1000, accuracy: 0.01)
    }

    func testSizesScaleTheOpenShape() {
        XCTAssertEqual(layout(.notch, .small).openRect.size, CGSize(width: 340, height: 130))
        XCTAssertEqual(layout(.notch, .large).openRect.size, CGSize(width: 440, height: 175))
        XCTAssertEqual(layout(.bottomLeft, .small).openRect.size, CGSize(width: 200, height: 200))
        XCTAssertEqual(layout(.bottomLeft, .large).openRect.size, CGSize(width: 290, height: 290))
        XCTAssertEqual(layout(.left(position: 0.5), .small).openRect.size, CGSize(width: 220, height: 260))
        XCTAssertEqual(layout(.left(position: 0.5), .large).openRect.size, CGSize(width: 290, height: 350))
    }

    func testCornersSitOnTheRealScreenCorners() {
        XCTAssertEqual(layout(.topLeft, .medium, bare).openRect, CGRect(x: 0, y: 760, width: 240, height: 240))
        XCTAssertEqual(layout(.topRight, .medium, bare).openRect, CGRect(x: 1360, y: 760, width: 240, height: 240))
        XCTAssertEqual(layout(.bottomLeft, .medium, bare).openRect, CGRect(x: 0, y: 0, width: 240, height: 240))
        XCTAssertEqual(layout(.bottomRight, .medium, bare).openRect, CGRect(x: 1360, y: 0, width: 240, height: 240))
    }

    func testVisibleDockPushesCornersAndEdgesPastIt() {
        let bottomDock = screen(dock: EdgeDock(side: .bottom, autohide: false), visible: CGRect(x: 0, y: 80, width: 1600, height: 920))
        XCTAssertEqual(layout(.bottomLeft, .medium, bottomDock).openRect.minY, 80, accuracy: 0.01)
        XCTAssertEqual(layout(.bottom(position: 0.5), .medium, bottomDock).openRect.minY, 80, accuracy: 0.01)
        XCTAssertEqual(layout(.topLeft, .medium, bottomDock).openRect.maxY, 1000, accuracy: 0.01)

        let leftDock = screen(dock: EdgeDock(side: .left, autohide: false), visible: CGRect(x: 70, y: 0, width: 1530, height: 976))
        XCTAssertEqual(layout(.bottomLeft, .medium, leftDock).openRect.minX, 70, accuracy: 0.01)
        XCTAssertEqual(layout(.left(position: 0.5), .medium, leftDock).openRect.minX, 70, accuracy: 0.01)
        XCTAssertEqual(layout(.bottomRight, .medium, leftDock).openRect.maxX, 1600, accuracy: 0.01)

        let rightDock = screen(dock: EdgeDock(side: .right, autohide: false), visible: CGRect(x: 0, y: 0, width: 1540, height: 976))
        XCTAssertEqual(layout(.right(position: 0.5), .medium, rightDock).openRect.maxX, 1540, accuracy: 0.01)
    }

    func testAutohidingDockInsetsNothing() {
        let hidden = screen(dock: EdgeDock(side: .bottom, autohide: true), visible: CGRect(x: 0, y: 0, width: 1600, height: 976))
        XCTAssertEqual(hidden.dockInset(for: .bottom), 0)
        XCTAssertEqual(layout(.bottomLeft, .medium, hidden).openRect.minY, 0, accuracy: 0.01)
    }

    func testDockOnAnotherEdgeOrAnotherScreenInsetsNothing() {
        // Dock is on the bottom but this display shows it on none of its edges.
        let s = screen(dock: EdgeDock(side: .bottom, autohide: false), visible: CGRect(x: 0, y: 0, width: 1600, height: 976))
        XCTAssertEqual(s.dockInset(for: .bottom), 0)
        XCTAssertEqual(s.dockInset(for: .left), 0)
    }

    func testEdgePositionSlidesAlongTheVisibleEdge() {
        let top = layout(.left(position: 0)).openRect
        let mid = layout(.left(position: 0.5)).openRect
        let bottom = layout(.left(position: 1)).openRect
        XCTAssertEqual(top.maxY, 960 - EdgeLayout.edgeMargin, accuracy: 0.01)         // below the menu bar
        XCTAssertEqual(bottom.minY, 80 + EdgeLayout.edgeMargin, accuracy: 0.01)        // above the Dock
        XCTAssertEqual(mid.midY, (top.midY + bottom.midY) / 2, accuracy: 0.01)
        XCTAssertEqual(top.minX, 0)
        XCTAssertEqual(layout(.right(position: 0.3)).openRect.maxX, 1600, accuracy: 0.01)

        let bl = layout(.bottom(position: 0)).openRect, br = layout(.bottom(position: 1)).openRect
        XCTAssertEqual(bl.minX, EdgeLayout.edgeMargin, accuracy: 0.01)
        XCTAssertEqual(br.maxX, 1600 - EdgeLayout.edgeMargin, accuracy: 0.01)
        XCTAssertEqual(bl.height, 250)                                                // it rises up by the drawer depth
    }

    func testPanelRectCoversTheOpenShapeAndStaysOnScreen() {
        for spot in EdgePlacement.pickerSpots + [.left(position: 0), .bottom(position: 1)] {
            let l = layout(spot)
            XCTAssertTrue(l.panelRect.contains(l.openRect), "\(spot)")
            XCTAssertTrue(frame.contains(l.panelRect), "\(spot)")
        }
    }

    func testNotchFromSafeAreaInsets() {
        XCTAssertNil(EdgeScreen.notch(topInset: 0, leftAreaMaxX: 700, rightAreaMinX: 900))
        XCTAssertEqual(EdgeScreen.notch(topInset: 32, leftAreaMaxX: 700, rightAreaMinX: 900), EdgeNotch(width: 200, height: 32))
        XCTAssertEqual(EdgeScreen.notch(topInset: 32, leftAreaMaxX: nil, rightAreaMinX: nil)?.height, 32)
    }

    // MARK: Hit testing

    func testOpenNotchHitTest() {
        let l = layout(.notch)
        XCTAssertTrue(l.openContains(CGPoint(x: 800, y: 900)))
        XCTAssertFalse(l.openContains(CGPoint(x: 800, y: 840)))              // below the shape
        XCTAssertFalse(l.openContains(CGPoint(x: 560, y: 990)))              // beside it
        // Concave top fillet: the web between the edge line and the circle is inside, the circle itself is not.
        let a = 190 - EdgeLayout.fillet + 2
        XCTAssertTrue(l.openContains(CGPoint(x: 800 + a, y: 998)))
        XCTAssertFalse(l.openContains(CGPoint(x: 800 + 188, y: 998)))
    }

    func testCollapsedHitTest() {
        let l = layout(.notch, .medium, screen(notch: EdgeNotch(width: 200, height: 32)))
        XCTAssertTrue(l.collapsedContains(CGPoint(x: 800, y: 990)))
        XCTAssertFalse(l.collapsedContains(CGPoint(x: 800, y: 900)))
        let c = layout(.bottomLeft, .medium, bare)
        XCTAssertTrue(c.collapsedContains(CGPoint(x: 3, y: 3)))
        XCTAssertFalse(c.collapsedContains(CGPoint(x: 60, y: 60)))
    }

    func testCornerQuarterCircleHitTest() {
        let l = layout(.bottomLeft, .medium, bare)   // 240 box, fillet 20
        let rho = l.cornerArcRadius(l.open)
        XCTAssertEqual(rho, (20 * 20 + 240 * 240).squareRoot() - 20, accuracy: 0.001)
        XCTAssertTrue(l.openContains(CGPoint(x: 100, y: 100)))
        XCTAssertTrue(l.openContains(CGPoint(x: 0.7 * rho, y: 0.7 * rho)))
        XCTAssertFalse(l.openContains(CGPoint(x: 0.75 * rho, y: 0.75 * rho)))
        XCTAssertFalse(l.openContains(CGPoint(x: -5, y: 100)))                // off the screen
        XCTAssertTrue(l.openContains(CGPoint(x: 2, y: 225)))                  // along the left edge, in the fillet web
    }

    func testEveryKindContainsItsContentRectAtEverySize() {
        for size in EdgeSize.allCases {
            for spot in EdgePlacement.pickerSpots {
                for s in [screen(), screen(notch: EdgeNotch(width: 200, height: 32))] {
                    let l = layout(spot, size, s)
                    let r = l.contentRect
                    let fill = l.paths(l.open).fill
                    for p in [CGPoint(x: r.minX + 1, y: r.minY + 1), CGPoint(x: r.maxX - 1, y: r.minY + 1),
                              CGPoint(x: r.minX + 1, y: r.maxY - 1), CGPoint(x: r.maxX - 1, y: r.maxY - 1),
                              CGPoint(x: r.midX, y: r.midY)] {
                        XCTAssertTrue(fill.contains(p, using: .winding), "\(spot) \(size) \(p)")
                    }
                }
            }
        }
    }

    func testContentClearsTheHardwareNotch() {
        let l = layout(.notch, .medium, screen(notch: EdgeNotch(width: 200, height: 32)))
        XCTAssertLessThanOrEqual(l.contentRect.maxY, 1000 - 32 - 5)
    }

    // MARK: Hover zone and pointer logic

    func testNotchHoverZone() {
        let l = layout(.notch, .medium, screen(notch: EdgeNotch(width: 200, height: 32)))
        XCTAssertTrue(l.hoverZonesContain(CGPoint(x: 800, y: 997)))
        XCTAssertTrue(l.hoverZonesContain(CGPoint(x: 800, y: 1000)))                         // the very top row
        XCTAssertTrue(l.hoverZonesContain(CGPoint(x: 800 + 106 + 39, y: 995)))               // collapsed half-width + 40
        XCTAssertFalse(l.hoverZonesContain(CGPoint(x: 800 + 106 + 45, y: 995)))
        XCTAssertFalse(l.hoverZonesContain(CGPoint(x: 800, y: 990)))                         // deeper than 6 pt
    }

    func testCornerHoverZoneIsTwoStrips() {
        let l = layout(.bottomLeft, .medium, bare)
        XCTAssertTrue(l.hoverZonesContain(CGPoint(x: 3, y: 50)))
        XCTAssertTrue(l.hoverZonesContain(CGPoint(x: 50, y: 3)))
        XCTAssertFalse(l.hoverZonesContain(CGPoint(x: 30, y: 30)))
        XCTAssertFalse(l.hoverZonesContain(CGPoint(x: 3, y: 90)))
    }

    func testDrawerHoverZoneFollowsItsPosition() {
        let l = layout(.right(position: 0.2))
        let y = l.origin.y
        XCTAssertTrue(l.hoverZonesContain(CGPoint(x: 1597, y: y + 30)))
        XCTAssertFalse(l.hoverZonesContain(CGPoint(x: 1597, y: y + 80)))
        XCTAssertFalse(l.hoverZonesContain(CGPoint(x: 1590, y: y)))
    }

    func testOpensOnTheStripAndStaysWithinTheSlackedSilhouette() {
        let l = layout(.notch)
        XCTAssertTrue(EdgePointerLogic.shouldBeOpen(wasOpen: false, pointer: CGPoint(x: 800, y: 997), layout: l))
        XCTAssertFalse(EdgePointerLogic.shouldBeOpen(wasOpen: false, pointer: CGPoint(x: 800, y: 900), layout: l))
        // Open: 150 pt tall × 1.08 = 162 pt of slack below the top edge.
        XCTAssertTrue(EdgePointerLogic.shouldBeOpen(wasOpen: true, pointer: CGPoint(x: 800, y: 1000 - 160), layout: l))
        XCTAssertFalse(EdgePointerLogic.shouldBeOpen(wasOpen: true, pointer: CGPoint(x: 800, y: 1000 - 166), layout: l))
        XCTAssertFalse(EdgePointerLogic.shouldBeOpen(wasOpen: true, pointer: CGPoint(x: 100, y: 990), layout: l))
    }

    func testTimingMatchesTheSpec() {
        XCTAssertEqual(EdgeTiming.openResponse, 0.42)
        XCTAssertEqual(EdgeTiming.openDamping, 0.74)
        XCTAssertEqual(EdgeTiming.closeResponse, 0.32)
        XCTAssertEqual(EdgeTiming.closeDamping, 0.95)
        XCTAssertEqual(EdgeTiming.closeDelay, 0.45)
        XCTAssertEqual(EdgeTiming.reducedMotionDuration, 0.12)
        XCTAssertEqual(EdgeLayout.openSlack, 1.08)
        XCTAssertEqual(EdgeLayout.hotZoneDepth, 6)
    }

    // MARK: Interpolation

    func testDimsInterpolateAndClamp() {
        let l = layout(.notch)
        XCTAssertEqual(l.dims(0), l.collapsed)
        XCTAssertEqual(l.dims(1), l.open)
        let over = l.dims(1.2)
        XCTAssertGreaterThan(over.along, l.open.along)
        XCTAssertEqual(over.fillet, l.open.fillet, accuracy: 0.0001)
    }

    // MARK: Codable and migration

    func testPlacementRoundTrip() throws {
        for spot in EdgePlacement.pickerSpots + [.left(position: 0.12), .bottom(position: 1)] {
            let data = try JSONEncoder().encode(spot)
            XCTAssertEqual(try JSONDecoder().decode(EdgePlacement.self, from: data), spot)
        }
    }

    func testConfigurationRoundTrip() throws {
        let config = EdgeConfiguration(placement: .right(position: 0.8), size: .large, display: .named("Studio Display"),
                                       hideInFullScreen: false, enabled: false)
        let back = try JSONDecoder().decode(EdgeConfiguration.self, from: JSONEncoder().encode(config))
        XCTAssertEqual(back, config)
        for d in [EdgeDisplayChoice.menuBar, .pointer, .named("X")] {
            XCTAssertEqual(try JSONDecoder().decode(EdgeDisplayChoice.self, from: JSONEncoder().encode(d)), d)
        }
    }

    func testMissingOrBrokenFieldsFallBackToDefaults() throws {
        let partial = try JSONDecoder().decode(EdgeConfiguration.self, from: Data(#"{"size":"small"}"#.utf8))
        XCTAssertEqual(partial, EdgeConfiguration(size: .small))
        let broken = try JSONDecoder().decode(EdgeConfiguration.self,
                                              from: Data(#"{"placement":{"kind":"sideways"},"size":"huge","enabled":false}"#.utf8))
        XCTAssertEqual(broken.placement, .notch)
        XCTAssertEqual(broken.size, .medium)
        XCTAssertFalse(broken.enabled)
        let clamped = try JSONDecoder().decode(EdgePlacement.self, from: Data(#"{"kind":"left","position":4}"#.utf8))
        XCTAssertEqual(clamped, .left(position: 1))
    }

    private func suite(_ name: String) -> UserDefaults {
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    func testDefaultsPersistAndPrefixesAreIsolated() {
        let d = suite("edgekit.tests.persist")
        defer { d.removePersistentDomain(forName: "edgekit.tests.persist") }
        XCTAssertEqual(EdgeConfiguration.load(from: d, prefix: "a."), EdgeConfiguration())
        let config = EdgeConfiguration(placement: .bottomRight, size: .small)
        config.save(to: d, prefix: "a.")
        XCTAssertEqual(EdgeConfiguration.load(from: d, prefix: "a."), config)
        XCTAssertEqual(EdgeConfiguration.load(from: d, prefix: "b."), EdgeConfiguration())
    }

    func testLegacyOnOffMigratesOnce() {
        let d = suite("edgekit.tests.migrate")
        defer { d.removePersistentDomain(forName: "edgekit.tests.migrate") }
        d.set(false, forKey: "legacy.showEdgeTab")
        let first = EdgeConfiguration.load(from: d, prefix: "p.", legacyEnabledKey: "legacy.showEdgeTab")
        XCTAssertFalse(first.enabled)
        XCTAssertEqual(first.placement, .notch)
        XCTAssertNil(d.object(forKey: "legacy.showEdgeTab"))
        // Later loads read the stored config; a stale legacy value can never override it again.
        d.set(true, forKey: "legacy.showEdgeTab")
        XCTAssertFalse(EdgeConfiguration.load(from: d, prefix: "p.", legacyEnabledKey: "legacy.showEdgeTab").enabled)
    }

    func testNoLegacyValueMeansEnabled() {
        let d = suite("edgekit.tests.nolegacy")
        defer { d.removePersistentDomain(forName: "edgekit.tests.nolegacy") }
        XCTAssertTrue(EdgeConfiguration.load(from: d, prefix: "p.", legacyEnabledKey: "legacy.showEdgeTab").enabled)
    }

    // MARK: System info parsing

    func testDockParsing() {
        XCTAssertEqual(EdgeDock.parse([:]), EdgeDock(side: .bottom, autohide: false))
        XCTAssertEqual(EdgeDock.parse(["orientation": "left", "autohide": true]), EdgeDock(side: .left, autohide: true))
        XCTAssertEqual(EdgeDock.parse(["orientation": "right", "autohide": NSNumber(value: 1)]), EdgeDock(side: .right, autohide: true))
        XCTAssertEqual(EdgeDock.parse(["orientation": "sideways"]).side, .bottom)
    }

    func testHotCornerParsing() {
        let parsed = EdgeHotCorners.parse(["wvous-tl-corner": 2, "wvous-tr-corner": 1, "wvous-bl-corner": NSNumber(value: 13), "wvous-br-corner": 0])
        XCTAssertEqual(parsed.active, [.topLeft, .bottomLeft])
        XCTAssertEqual(EdgeHotCorners.parse([:]).active, [])
        let system = EdgeSystemInfo.parse(dockPreferences: ["orientation": "left", "wvous-br-corner": 5])
        XCTAssertEqual(system.dock.side, .left)
        XCTAssertEqual(system.hotCorners.active, [.bottomRight])
    }

    func testWarnings() {
        let system = EdgeSystemInfo(dock: EdgeDock(side: .bottom, autohide: true),
                                    hotCorners: EdgeHotCorners(active: [.bottomLeft]))
        XCTAssertEqual(EdgeWarning.warnings(for: EdgeConfiguration(placement: .bottomLeft), system: system, spotClaimed: false),
                       [.hotCorner(.bottomLeft), .dockAutohide(.bottom)])
        XCTAssertEqual(EdgeWarning.warnings(for: EdgeConfiguration(placement: .topLeft), system: system, spotClaimed: false), [])
        XCTAssertEqual(EdgeWarning.warnings(for: EdgeConfiguration(placement: .left(position: 0.5)), system: system, spotClaimed: false), [])
        XCTAssertEqual(EdgeWarning.warnings(for: EdgeConfiguration(placement: .bottom(position: 0.5)), system: system, spotClaimed: false),
                       [.dockAutohide(.bottom)])
        XCTAssertEqual(EdgeWarning.warnings(for: EdgeConfiguration(placement: .right(position: 0.5)), system: EdgeSystemInfo(), spotClaimed: true),
                       [.spotReserved])
        XCTAssertEqual(EdgeWarning.warnings(for: EdgeConfiguration(placement: .notch), system: EdgeSystemInfo(), spotClaimed: true), [])
    }

    // MARK: Reserved spot, full screen, visibility, displays

    func testReservedSpotRule() {
        XCTAssertTrue(EdgeReservedSpot.covers(.right(position: 0.35)))
        XCTAssertTrue(EdgeReservedSpot.covers(.right(position: 0.5)))
        XCTAssertTrue(EdgeReservedSpot.covers(.right(position: 0.65)))
        XCTAssertFalse(EdgeReservedSpot.covers(.right(position: 0.34)))
        XCTAssertFalse(EdgeReservedSpot.covers(.right(position: 0.66)))
        XCTAssertFalse(EdgeReservedSpot.covers(.left(position: 0.5)))
        XCTAssertFalse(EdgeReservedSpot.covers(.notch))
        XCTAssertTrue(EdgeReservedSpot.hides(.right(position: 0.5), spotClaimed: true))
        XCTAssertFalse(EdgeReservedSpot.hides(.right(position: 0.5), spotClaimed: false))
        XCTAssertFalse(EdgeReservedSpot.hides(.right(position: 0.1), spotClaimed: true))
        XCTAssertTrue(EdgeReservedSpot.isClaimed(infoValues: [nil, true, nil]))
        XCTAssertTrue(EdgeReservedSpot.isClaimed(infoValues: [NSNumber(value: true)]))
        XCTAssertFalse(EdgeReservedSpot.isClaimed(infoValues: [nil, false, "YES", NSNumber(value: false)]))
    }

    func testVisibilityRules() {
        let on = EdgeConfiguration()
        XCTAssertTrue(EdgeVisibility.shouldShow(config: on, spotClaimed: false, fullScreenActive: false))
        XCTAssertFalse(EdgeVisibility.shouldShow(config: EdgeConfiguration(enabled: false), spotClaimed: false, fullScreenActive: false))
        XCTAssertFalse(EdgeVisibility.shouldShow(config: on, spotClaimed: false, fullScreenActive: true))
        XCTAssertTrue(EdgeVisibility.shouldShow(config: EdgeConfiguration(hideInFullScreen: false), spotClaimed: false, fullScreenActive: true))
        XCTAssertFalse(EdgeVisibility.shouldShow(config: EdgeConfiguration(placement: .right(position: 0.5)), spotClaimed: true, fullScreenActive: false))
        XCTAssertTrue(EdgeVisibility.shouldShow(config: EdgeConfiguration(placement: .right(position: 0.9)), spotClaimed: true, fullScreenActive: false))
    }

    func testFullScreenDetection() {
        let plain = EdgeScreen(frame: frame, visibleFrame: frame)
        let fullWindow = [CGRect(x: 0, y: 0, width: 1600, height: 1000)]
        XCTAssertTrue(EdgeFullScreen.isFullScreen(screen: plain, windowBounds: fullWindow, menuBarOnScreen: false))
        XCTAssertFalse(EdgeFullScreen.isFullScreen(screen: plain, windowBounds: fullWindow, menuBarOnScreen: true))
        XCTAssertFalse(EdgeFullScreen.isFullScreen(screen: plain, windowBounds: [CGRect(x: 100, y: 100, width: 800, height: 600)], menuBarOnScreen: false))
        XCTAssertFalse(EdgeFullScreen.isFullScreen(screen: plain, windowBounds: [], menuBarOnScreen: false))
        // Notched Mac: a zoomed window fills everything below the notch-height menu bar — NOT full screen.
        let notched = EdgeScreen(frame: frame, visibleFrame: CGRect(x: 0, y: 0, width: 1600, height: 968), notch: EdgeNotch(width: 200, height: 32))
        let zoomed = [CGRect(x: 0, y: 0, width: 1600, height: 968)]
        XCTAssertFalse(EdgeFullScreen.isFullScreen(screen: notched, windowBounds: zoomed, menuBarOnScreen: true))
        XCTAssertTrue(EdgeFullScreen.isFullScreen(screen: notched, windowBounds: zoomed, menuBarOnScreen: false))
    }

    func testMenuBarVisibleDetection() {
        let screen = EdgeScreen(frame: frame, visibleFrame: frame)
        let bar = (layer: 24, bounds: CGRect(x: 0, y: 968, width: 1600, height: 32))
        XCTAssertTrue(EdgeFullScreen.menuBarVisible(on: screen, windows: [bar], menuLayer: 24))
        XCTAssertFalse(EdgeFullScreen.menuBarVisible(on: screen, windows: [(layer: 0, bounds: bar.bounds)], menuLayer: 24))
        XCTAssertFalse(EdgeFullScreen.menuBarVisible(on: screen, windows: [(layer: 24, bounds: CGRect(x: 0, y: 500, width: 1600, height: 32))], menuLayer: 24))
        XCTAssertFalse(EdgeFullScreen.menuBarVisible(on: screen, windows: [], menuLayer: 24))
    }

    func testDisplayResolution() {
        let displays = [EdgeDisplayInfo(name: "Built-in", frame: CGRect(x: 0, y: 0, width: 1600, height: 1000)),
                        EdgeDisplayInfo(name: "Studio", frame: CGRect(x: 1600, y: 0, width: 2560, height: 1440))]
        let away = CGPoint(x: 2000, y: 500)
        XCTAssertEqual(EdgeDisplayResolver.index(for: .menuBar, displays: displays, pointer: away), 0)
        XCTAssertEqual(EdgeDisplayResolver.index(for: .pointer, displays: displays, pointer: away), 1)
        XCTAssertEqual(EdgeDisplayResolver.index(for: .pointer, displays: displays, pointer: CGPoint(x: 10, y: 10)), 0)
        XCTAssertEqual(EdgeDisplayResolver.index(for: .named("Studio"), displays: displays, pointer: .zero), 1)
        XCTAssertEqual(EdgeDisplayResolver.index(for: .named("Unplugged"), displays: displays, pointer: .zero), 0)
        XCTAssertNil(EdgeDisplayResolver.index(for: .menuBar, displays: [], pointer: .zero))
    }

    // MARK: Settings picker

    func testSpotPickerMapsClicksToSpots() {
        let size = CGSize(width: 300, height: 168)
        XCTAssertEqual(EdgeSpotPicker.placement(at: CGPoint(x: 150, y: 8), in: size), .notch)
        XCTAssertEqual(EdgeSpotPicker.placement(at: CGPoint(x: 8, y: 8), in: size), .topLeft)
        XCTAssertEqual(EdgeSpotPicker.placement(at: CGPoint(x: 292, y: 8), in: size), .topRight)
        XCTAssertEqual(EdgeSpotPicker.placement(at: CGPoint(x: 8, y: 160), in: size), .bottomLeft)
        XCTAssertEqual(EdgeSpotPicker.placement(at: CGPoint(x: 292, y: 160), in: size), .bottomRight)
        XCTAssertEqual(EdgeSpotPicker.placement(at: CGPoint(x: 6, y: 84), in: size), .left(position: 0.5))
        XCTAssertEqual(EdgeSpotPicker.placement(at: CGPoint(x: 294, y: 40), in: size), .right(position: 0))
        XCTAssertEqual(EdgeSpotPicker.placement(at: CGPoint(x: 150, y: 164), in: size), .bottom(position: 0.5))
        XCTAssertNil(EdgeSpotPicker.placement(at: CGPoint(x: 150, y: 84), in: size))
        XCTAssertEqual(EdgePlacement.left(position: 0.2).withPosition(2), .left(position: 1))
        XCTAssertEqual(EdgePlacement.notch.withPosition(0.3), .notch)
    }

    // MARK: Localization

    func testEveryEdgeKeyExistsInBothLanguages() throws {
        func table(_ code: String) throws -> [String: String] {
            let path = try XCTUnwrap(Bundle.main.path(forResource: "Localizable", ofType: "strings", inDirectory: nil, forLocalization: code))
            return try XCTUnwrap(NSDictionary(contentsOfFile: path) as? [String: String])
        }
        let en = try table("en"), es = try table("es")
        let keys = en.keys.filter { $0.hasPrefix("edge.") }
        XCTAssertGreaterThan(keys.count, 30)
        for key in keys {
            XCTAssertFalse((en[key] ?? "").isEmpty, key)
            XCTAssertFalse((es[key] ?? "").isEmpty, "missing es: \(key)")
        }
        XCTAssertEqual(Set(keys), Set(es.keys.filter { $0.hasPrefix("edge.") }))
    }

    // MARK: Snapshots (opt-in: TEST_RUNNER_EDGEKIT_SNAPSHOT_DIR=<dir>)

    @MainActor
    func testExportSnapshotsWhenAsked() throws {
        guard let dir = ProcessInfo.processInfo.environment["EDGEKIT_SNAPSHOT_DIR"] else { throw XCTSkip("no snapshot dir") }
        SnapshotExporter.exportEdgeKit(to: URL(fileURLWithPath: dir, isDirectory: true))
        let files = try FileManager.default.contentsOfDirectory(atPath: dir).filter { $0.hasSuffix(".png") }
        XCTAssertGreaterThanOrEqual(files.count, 20)
    }

    // MARK: Demo animation (README GIF)

    func testDemoSpringSettlesAndOvershoots() {
        XCTAssertEqual(EdgeDemoAnimation.spring(0, response: 0.42, damping: 0.74), 0)
        XCTAssertEqual(EdgeDemoAnimation.spring(3, response: 0.42, damping: 0.74), 1, accuracy: 0.001)
        let peak = stride(from: 0.0, to: 1.0, by: 0.01).map { EdgeDemoAnimation.spring($0, response: 0.42, damping: 0.74) }.max() ?? 0
        XCTAssertGreaterThan(peak, 1)   // underdamped: a small overshoot, like the live spring
    }

    func testDemoTimelineOpensThenCloses() {
        let frames = EdgeDemoAnimation.frames(fps: 30)
        XCTAssertEqual(frames.count, 150)
        XCTAssertEqual(frames.first, EdgeDemoAnimation.Frame(amount: 0, travel: 0))
        XCTAssertGreaterThan(frames[75].amount, 0.95)   // 2.5 s: open, pointer on the hint
        XCTAssertEqual(frames[75].travel, 1)
        XCTAssertLessThan(frames.last!.amount, 0.02)    // closed again before the loop restarts
        XCTAssertEqual(frames.last!.travel, 0, accuracy: 0.001)
    }
}
