import AppKit
import SwiftUI

/// Renders the demo popover in every appearance mode plus the expanded notch island to PNG files and quits.
/// Used for README screenshots and visual checks: `ReviewBar -demo YES -snapshot <dir>`.
@MainActor
enum SnapshotExporter {
    static func runIfRequested() {
        guard let dir = UserDefaults.standard.string(forKey: "snapshot") else { return }
        let output = URL(fileURLWithPath: dir, isDirectory: true)
        try? FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

        let suite = UserDefaults(suiteName: "reviewbar.snapshot") ?? .standard
        for mode in AppearanceMode.allCases {
            for scheme in [ColorScheme.light, .dark] {
                let store = ReviewStore(defaults: suite, isDemoMode: true)
                store.appearanceMode = mode
                let view = PopoverView(store: store)
                    .environment(\.colorScheme, scheme)
                    .fixedSize()
                let name = "popover-\(mode.rawValue)-\(scheme == .dark ? "dark" : "light").png"
                render(
                    view: view,
                    appearance: scheme == .dark ? .darkAqua : .aqua,
                    backgroundColor: NSColor(calibratedRed: 0.36, green: 0.29, blue: 0.56, alpha: 1),
                    to: output.appendingPathComponent(name)
                )
            }
        }

        let islandView = IslandSnapshotCanvas(event: IslandEvent.demoApproved())
            .environment(\.colorScheme, .dark)
            .fixedSize()
        render(
            view: islandView,
            appearance: .darkAqua,
            backgroundColor: .clear,
            to: output.appendingPathComponent("island.png")
        )

        let demoSummary = NubSummary.make(from: DemoData.items().map(\.status))
        let flight = NubSummary.make(from: [.live, .live, .live, .inReview, .waiting])
        let allLive = NubSummary.make(from: [.live, .live, .live, .live])
        let variants: [(String, Bool, NubSummary)] = [
            ("edge-nub-collapsed", false, flight),
            ("edge-nub-collapsed-rejected", false, demoSummary),
            ("edge-nub-open", true, flight),
            ("edge-nub-open-rejected", true, demoSummary),
            ("edge-nub-open-green", true, allLive)
        ]
        for (name, isOpen, summary) in variants {
            render(
                view: NubSnapshotCanvas(open: isOpen, summary: summary).environment(\.colorScheme, .dark).fixedSize(),
                appearance: .darkAqua,
                backgroundColor: .clear,
                to: output.appendingPathComponent("\(name).png")
            )
        }

        exit(0)
    }

    private static func render<V: View>(
        view: V,
        appearance: NSAppearance.Name,
        backgroundColor: NSColor,
        to destination: URL
    ) {
        let host = NSHostingView(rootView: view)
        host.frame.size = host.fittingSize
        let window = NSWindow(
            contentRect: NSRect(x: -10_000, y: -10_000, width: host.frame.width, height: host.frame.height),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.appearance = NSAppearance(named: appearance)
        window.backgroundColor = backgroundColor
        window.contentView = host
        window.orderFrontRegardless()
        host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        if let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
            host.cacheDisplay(in: host.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: destination)
        }
        window.orderOut(nil)
    }
}

private struct IslandSnapshotCanvas: View {
    let event: IslandEvent

    var body: some View {
        ZStack(alignment: .top) {
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0x2A / 255.0, green: 0x8F / 255.0, blue: 0xB5 / 255.0),
                        Color(red: 0x16 / 255.0, green: 0x3A / 255.0, blue: 0x5C / 255.0),
                        Color(red: 0x0C / 255.0, green: 0x14 / 255.0, blue: 0x24 / 255.0)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                RadialGradient(
                    colors: [Color(red: 0.24, green: 0.75, blue: 0.86, opacity: 0.72), .clear],
                    center: UnitPoint(x: 0.18, y: 0.30),
                    startRadius: 10,
                    endRadius: 210
                )

                RadialGradient(
                    colors: [Color(red: 1.0, green: 0.38, blue: 0.16, opacity: 0.68), .clear],
                    center: UnitPoint(x: 0.84, y: 0.86),
                    startRadius: 10,
                    endRadius: 190
                )
            }

            IslandSurfaceView(
                event: event,
                iconImage: nil,
                isExpanded: true,
                ringProgress: event.newStatus.pipelineFraction,
                onOpenASC: {},
                onClose: {},
                onHoverChanged: { _ in }
            )
        }
        .frame(width: 440, height: 172, alignment: .top)
        .clipped()
    }
}

/// The nub on a stand-in wallpaper, right edge = screen edge.
private struct NubSnapshotCanvas: View {
    let open: Bool
    let summary: NubSummary

    var body: some View {
        ZStack(alignment: .trailing) {
            LinearGradient(
                colors: [Color(hex: 0x6A3550), Color(hex: 0x2B3F6E), Color(hex: 0x1D5560)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            EdgeNubBody(open: open ? 1 : 0, hovering: open, summary: summary, reduceMotion: true, liveGlass: false)
                .frame(width: NubMetrics.windowSize.width, height: NubMetrics.windowSize.height)
        }
        .frame(width: 300, height: NubMetrics.windowSize.height)
    }
}
