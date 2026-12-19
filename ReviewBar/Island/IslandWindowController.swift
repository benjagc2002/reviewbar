import AppKit
import SwiftUI

@MainActor
protocol IslandPresenting: AnyObject {
    func present(events: [IslandEvent], iconImages: [String: NSImage], duration: TimeInterval)
    func updateIcons(_ iconImages: [String: NSImage])
}

/// Manages the lifecycle, positioning, animation, hover-pause timer, and event queue for the notch island.
@MainActor
final class IslandWindowController: IslandPresenting {
    static let shared = IslandWindowController()

    private let state = IslandPresentationState()
    private var panel: IslandPanel?
    private var dismissLogic = IslandAutoDismissLogic()
    private var dismissTask: Task<Void, Never>?
    private var animationTask: Task<Void, Never>?
    private var pendingQueue: [(event: IslandEvent, duration: TimeInterval)] = []
    private var cachedIcons: [String: NSImage] = [:]

    private init() {}

    func present(
        events: [IslandEvent],
        iconImages: [String: NSImage] = [:],
        duration: TimeInterval = IslandAutoDismissLogic.defaultDuration
    ) {
        guard !events.isEmpty else { return }
        cachedIcons.merge(iconImages) { _, new in new }

        if state.event == nil {
            let first = events[0]
            if events.count > 1 {
                pendingQueue.append(contentsOf: events.dropFirst().map { ($0, duration) })
            }
            show(event: first, duration: duration)
        } else {
            pendingQueue.append(contentsOf: events.map { ($0, duration) })
        }
    }

    func present(
        event: IslandEvent,
        iconImage: NSImage? = nil,
        duration: TimeInterval = IslandAutoDismissLogic.defaultDuration
    ) {
        if let iconImage, !event.bundleID.isEmpty {
            cachedIcons[event.bundleID] = iconImage
        }
        present(events: [event], iconImages: cachedIcons, duration: duration)
    }

    func updateIcons(_ iconImages: [String: NSImage]) {
        cachedIcons.merge(iconImages) { _, new in new }
        if let active = state.event, !active.bundleID.isEmpty, let image = cachedIcons[active.bundleID] {
            state.iconImage = image
        }
    }

    func dismissImmediately() {
        dismissTask?.cancel()
        dismissTask = nil
        animationTask?.cancel()
        animationTask = nil
        dismissLogic.dismiss()
        pendingQueue.removeAll()
        state.isExpanded = false
        state.event = nil
        panel?.orderOut(nil)
    }

    private func show(event: IslandEvent, duration: TimeInterval) {
        dismissTask?.cancel()
        dismissTask = nil
        animationTask?.cancel()
        animationTask = nil

        let panel = ensurePanel()
        positionPanelAtTopCenter(panel)

        state.event = event
        state.iconImage = event.bundleID.isEmpty ? nil : cachedIcons[event.bundleID]
        state.isExpanded = false
        state.ringProgress = 0

        panel.orderFrontRegardless()

        dismissLogic.start(duration: duration, at: Date())
        scheduleDismissTimerIfNeeded()

        animationTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(20))
            guard let self, !Task.isCancelled, self.state.event?.id == event.id else { return }

            withAnimation(.spring(response: 0.44, dampingFraction: 0.78)) {
                self.state.isExpanded = true
            }

            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled, self.state.event?.id == event.id else { return }

            withAnimation(.spring(response: 0.72, dampingFraction: 0.84)) {
                self.state.ringProgress = event.newStatus.pipelineFraction
            }
        }
    }

    private func handleHoverChanged(_ hovering: Bool) {
        let now = Date()
        dismissLogic.setHovered(hovering, at: now)
        if hovering {
            dismissTask?.cancel()
            dismissTask = nil
        } else {
            scheduleDismissTimerIfNeeded()
        }
    }

    private func handleOpenASC() {
        guard let event = state.event else { return }
        if !event.isDemoMode, let url = event.appStoreConnectURL {
            NSWorkspace.shared.open(url)
        }
        animateDismiss()
    }

    private func scheduleDismissTimerIfNeeded() {
        dismissTask?.cancel()
        dismissTask = nil

        guard let delay = dismissLogic.timeUntilDismiss(at: Date()) else { return }

        dismissTask = Task { @MainActor [weak self] in
            if delay > 0 {
                try? await Task.sleep(for: .seconds(delay))
            }
            guard let self, !Task.isCancelled else { return }
            if self.dismissLogic.shouldDismiss(at: Date()) {
                self.animateDismiss()
            } else {
                self.scheduleDismissTimerIfNeeded()
            }
        }
    }

    private func animateDismiss() {
        dismissTask?.cancel()
        dismissTask = nil
        animationTask?.cancel()
        animationTask = nil
        dismissLogic.dismiss()

        withAnimation(.spring(response: 0.28, dampingFraction: 0.92)) {
            state.isExpanded = false
        }

        animationTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(320))
            guard let self, !Task.isCancelled else { return }

            self.panel?.orderOut(nil)
            self.state.event = nil
            self.state.ringProgress = 0

            if !self.pendingQueue.isEmpty {
                let next = self.pendingQueue.removeFirst()
                try? await Task.sleep(for: .milliseconds(160))
                guard !Task.isCancelled else { return }
                self.show(event: next.event, duration: next.duration)
            }
        }
    }

    private func ensurePanel() -> IslandPanel {
        if let existing = panel {
            return existing
        }

        let initialRect = NSRect(origin: .zero, size: IslandMetrics.panelSize)
        let newPanel = IslandPanel(contentRect: initialRect)
        let rootView = IslandView(
            state: state,
            onOpenASC: { [weak self] in self?.handleOpenASC() },
            onClose: { [weak self] in self?.animateDismiss() },
            onHoverChanged: { [weak self] hovering in self?.handleHoverChanged(hovering) }
        )
        let hostingView = NSHostingView(rootView: rootView)
        hostingView.frame = NSRect(origin: .zero, size: IslandMetrics.panelSize)
        newPanel.contentView = hostingView
        panel = newPanel
        return newPanel
    }

    private func positionPanelAtTopCenter(_ panel: IslandPanel) {
        guard let screen = menuBarScreen() else { return }
        let width = IslandMetrics.panelSize.width
        let height = IslandMetrics.panelSize.height
        let x = round(screen.frame.midX - width / 2)
        let y = screen.frame.maxY - height
        panel.setFrame(NSRect(x: x, y: y, width: width, height: height), display: true)
    }

    private func menuBarScreen() -> NSScreen? {
        if let main = NSScreen.main, main.frame.maxY - main.visibleFrame.maxY > 0 {
            return main
        }
        if let primary = NSScreen.screens.first(where: { $0.frame.origin == .zero }) {
            return primary
        }
        return NSScreen.main ?? NSScreen.screens.first
    }
}
