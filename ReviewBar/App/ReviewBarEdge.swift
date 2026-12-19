import AppKit
import Observation
import SwiftUI

/// ReviewBar's side of EdgeKit: its colours, its content per shape, and what a click does.
@MainActor
final class ReviewBarEdge {
    static let shared = ReviewBarEdge()

    static let keyPrefix = "reviewbar.edge."
    static let legacyShowEdgeTabKey = "reviewbar.showEdgeTab"

    private(set) var store: ReviewStore?
    let controller: EdgeController
    private var started = false

    private init() {
        // The builder is called from SwiftUI's body, so it reads the store lazily.
        controller = EdgeController(
            keyPrefix: Self.keyPrefix,
            legacyEnabledKey: Self.legacyShowEdgeTabKey,
            accent: ReviewSummary.brandYellow,
            attention: ReviewSummary.alertRed,
            content: { kind, size in
                guard let store = ReviewBarEdge.shared.store else { return AnyView(EmptyView()) }
                return AnyView(ReviewBarEdgeContent(store: store, kind: kind, size: size))
            },
            onClick: { ReviewBarEdge.openPopover() }
        )
    }

    func start(store: ReviewStore) {
        guard !started else { return }
        // Unit tests host the app; they must not put a panel on the screen.
        guard NSClassFromString("XCTestCase") == nil else { return }
        started = true
        self.store = store
        controller.start()
        sync()
        track()
    }

    private func track() {
        guard let store else { return }
        withObservationTracking {
            _ = store.items.map(\.status)
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.sync()
                self?.track()
            }
        }
    }

    private func sync() {
        guard let store else { return }
        let summary = ReviewSummary.make(from: store.items.map(\.status))
        controller.needsAttention = summary.needsAttention
        controller.accessibilityLabel = NSLocalizedString("reviewbar.edge.a11y.label", comment: "")
        controller.accessibilityValue = summary.needsAttention
            ? String(format: NSLocalizedString("reviewbar.edge.a11y.valueRejected", comment: ""), summary.live, summary.total, summary.rejected)
            : String(format: NSLocalizedString("reviewbar.edge.a11y.value", comment: ""), summary.live, summary.total)
    }

    // MARK: Click → the menu-bar popover

    /// Opens the menu-bar popover by clicking the app's own status item. Never activates the app itself.
    static func openPopover() {
        statusButton()?.performClick(nil)
    }

    private static func statusButton() -> NSStatusBarButton? {
        for window in NSApp.windows where String(describing: type(of: window)).contains("StatusBar") {
            if let button = find(in: window.contentView) { return button }
        }
        return nil
    }

    private static func find(in view: NSView?) -> NSStatusBarButton? {
        guard let view else { return nil }
        if let b = view as? NSStatusBarButton { return b }
        for sub in view.subviews { if let b = find(in: sub) { return b } }
        return nil
    }
}
