import AppKit
import SwiftUI

/// Borderless, non-activating, never-key panel. Never steals focus.
final class NubPanel: NSPanel {
    init(size: NSSize) {
        super.init(contentRect: NSRect(origin: .zero, size: size),
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isFloatingPanel = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isMovable = false
        isReleasedWhenClosed = false
        animationBehavior = .none
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Hosting view that is transparent to the pointer outside the silhouette and forwards clicks to the controller.
final class NubHostingView: NSHostingView<EdgeNubView> {
    weak var controller: EdgeNubController?

    required init(rootView: EdgeNubView) { super.init(rootView: rootView) }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override var acceptsFirstResponder: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        let p = CGPoint(x: local.x, y: isFlipped ? local.y : bounds.height - local.y)
        let open = controller?.model.hovering ?? false
        return NubMetrics.pointerHits(p, open: open) ? self : nil
    }

    override func mouseDown(with event: NSEvent) { controller?.clicked() }
}

/// Owns the panel, the pointer tracking and the Dial-presence / preference visibility.
@MainActor
final class EdgeNubController: NSObject {
    static let shared = EdgeNubController()

    let model = EdgeNubModel()
    private var store: ReviewStore?
    private let panel = NubPanel(size: NubMetrics.windowSize)
    private var host: NubHostingView!
    private var closeTimer: Timer?
    private var monitors: [Any] = []
    private var dialRunning = false
    private var started = false

    func start(store: ReviewStore) {
        guard !started else { return }
        started = true
        self.store = store

        refreshMotionPolicy()
        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(self, selector: #selector(refreshMotionPolicy),
                       name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        ws.addObserver(self, selector: #selector(appLaunched(_:)),
                       name: NSWorkspace.didLaunchApplicationNotification, object: nil)
        ws.addObserver(self, selector: #selector(appTerminated(_:)),
                       name: NSWorkspace.didTerminateApplicationNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        dialRunning = DialPresence.isRunning(bundleIDs: NSWorkspace.shared.runningApplications.map(\.bundleIdentifier))

        host = NubHostingView(rootView: EdgeNubView(model: model))
        host.controller = self
        host.frame = NSRect(origin: .zero, size: NubMetrics.windowSize)
        panel.contentView = host
        panel.ignoresMouseEvents = true   // toggled on while the pointer is over the silhouette
        positionPanel()

        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged]
        if let g = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] _ in
            Task { @MainActor in self?.pointerMoved() }
        }) { monitors.append(g) }
        if let l = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] e in
            self?.pointerMoved(); return e
        }) { monitors.append(l) }

        sync()
        trackStore()
    }

    // MARK: State

    private func trackStore() {
        guard let store else { return }
        withObservationTracking {
            _ = store.showEdgeTab
            _ = store.items.map(\.status)
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.sync()
                self?.trackStore()
            }
        }
    }

    private func sync() {
        guard let store else { return }
        model.summary = NubSummary.make(from: store.items.map(\.status))
        let show = DialPresence.shouldShowNub(showEdgeTab: store.showEdgeTab, dialRunning: dialRunning)
        if show {
            panel.orderFrontRegardless()
        } else {
            closeTimer?.invalidate(); closeTimer = nil
            model.hovering = false
            panel.ignoresMouseEvents = true
            panel.orderOut(nil)
        }
    }

    @objc private func refreshMotionPolicy() {
        model.reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    @objc private func appLaunched(_ note: Notification) {
        guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              app.bundleIdentifier == DialPresence.dialBundleID else { return }
        dialRunning = true
        sync()
    }

    @objc private func appTerminated(_ note: Notification) {
        guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              app.bundleIdentifier == DialPresence.dialBundleID else { return }
        // The terminating app can still be listed; judge by the rest.
        let others = NSWorkspace.shared.runningApplications
            .filter { $0.processIdentifier != app.processIdentifier }
            .map(\.bundleIdentifier)
        dialRunning = DialPresence.isRunning(bundleIDs: others)
        sync()
    }

    @objc private func screensChanged() { positionPanel() }

    // MARK: Geometry

    private func positionPanel() {
        guard let frame = NSScreen.screens.first?.frame else { return }   // the primary display
        let size = NubMetrics.windowSize
        let position = (UserDefaults.standard.object(forKey: "reviewbar.edgeTabPosition") as? Double)
            ?? NubMetrics.defaultVerticalPosition
        let y = NubMetrics.panelOriginY(screenFrame: frame, verticalPosition: position)
        panel.setFrame(NSRect(x: frame.maxX - size.width, y: y, width: size.width, height: size.height), display: true)
    }

    private func localPoint(_ screenPoint: NSPoint) -> CGPoint {
        CGPoint(x: screenPoint.x - panel.frame.minX, y: panel.frame.maxY - screenPoint.y)
    }

    // MARK: Pointer

    private func pointerMoved() {
        guard panel.isVisible else { return }
        let onNub = NubMetrics.pointerHits(localPoint(NSEvent.mouseLocation), open: model.hovering)
        panel.ignoresMouseEvents = !(onNub || model.hovering)
        if onNub {
            closeTimer?.invalidate(); closeTimer = nil
            if !model.hovering { model.hovering = true }
        } else if model.hovering, closeTimer == nil {
            // Linger a moment so a pointer that slips off the rim doesn't slam it shut.
            closeTimer = Timer.scheduledTimer(withTimeInterval: NubMetrics.closeDelay, repeats: false) { [weak self] _ in
                Task { @MainActor in
                    guard let self else { return }
                    self.closeTimer = nil
                    let still = NubMetrics.pointerHits(self.localPoint(NSEvent.mouseLocation), open: true)
                    if !still {
                        self.model.hovering = false
                        self.panel.ignoresMouseEvents = true
                    }
                }
            }
        }
    }

    // MARK: Click

    /// Opens the menu-bar popover by clicking the app's own status item. Never activates the app itself.
    func clicked() {
        guard model.hovering, let button = Self.statusButton() else { return }
        button.performClick(nil)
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
