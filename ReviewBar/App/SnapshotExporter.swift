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

        exportEdgeKit(to: output.appendingPathComponent("edgekit", isDirectory: true))

        exit(0)
    }

    /// EdgeKit: every shape kind open and collapsed (notch with and without a real notch, a corner, a drawer)
    /// and the settings section in English and Spanish.
    static func exportEdgeKit(to dir: URL) {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let suite = UserDefaults(suiteName: "reviewbar.snapshot.edge") ?? .standard
        let store = ReviewStore(defaults: suite, isDemoMode: true)
        let content: EdgeContentBuilder = { kind, size in
            AnyView(ReviewBarEdgeContent(store: store, kind: kind, size: size))
        }
        let frame = CGRect(x: 0, y: 0, width: 900, height: 560)
        let plain = EdgeScreen(frame: frame, visibleFrame: CGRect(x: 0, y: 70, width: 900, height: 466))
        let notched = EdgeScreen(frame: frame, visibleFrame: CGRect(x: 0, y: 70, width: 900, height: 458),
                                 notch: EdgeNotch(width: 200, height: 32))
        let yellow = ReviewSummary.brandYellow
        let cases: [(String, EdgeScreen, EdgePlacement, EdgeSize, Bool)] = [
            ("notch-real", notched, .notch, .medium, false),
            ("notch-none", plain, .notch, .medium, false),
            ("corner-bottomLeft", plain, .bottomLeft, .medium, false),
            ("drawer-left", plain, .left(position: 0.4), .medium, false),
            ("corner-topRight", plain, .topRight, .small, false),
            ("drawer-bottom", plain, .bottom(position: 0.5), .large, false),
            ("drawer-right", plain, .right(position: 0.2), .small, false),
        ]
        for (name, screen, placement, size, attention) in cases {
            for isOpen in [true, false] {
                let scene = EdgePreviewScene(screen: screen, placement: placement, size: size, open: isOpen,
                                             accent: yellow, needsAttention: attention, content: content)
                render(view: scene.environment(\.colorScheme, .dark).fixedSize(), appearance: .darkAqua,
                       backgroundColor: .clear, to: dir.appendingPathComponent("\(name)-\(isOpen ? "open" : "collapsed").png"))
            }
        }
        // `-edgeAnimation YES`: the hover loop as numbered frames for the README GIF.
        if UserDefaults.standard.bool(forKey: "edgeAnimation") {
            let anim = dir.appendingPathComponent("anim", isDirectory: true)
            try? FileManager.default.createDirectory(at: anim, withIntermediateDirectories: true)
            for (i, f) in EdgeDemoAnimation.frames().enumerated() {
                let url = anim.appendingPathComponent(String(format: "frame-%03d.png", i))
                let scene = EdgePreviewScene(screen: notched, placement: .notch, open: false, accent: yellow,
                                             content: content, amount: f.amount, pointerTravel: f.travel,
                                             pointerRest: CGPoint(x: 600, y: 250))
                render(view: scene.environment(\.colorScheme, .dark).fixedSize(), appearance: .darkAqua,
                       backgroundColor: .clear, to: url)
            }
        }
        // Attention: the hint turns red.
        render(view: EdgePreviewScene(screen: notched, placement: .notch, open: false, accent: yellow,
                                      needsAttention: true, content: content).fixedSize(),
               appearance: .darkAqua, backgroundColor: .clear, to: dir.appendingPathComponent("notch-real-collapsed-attention.png"))

        // Settings section, EN and ES.
        for (code, bundle) in [("en", Bundle.main.path(forResource: "en", ofType: "lproj")),
                               ("es", Bundle.main.path(forResource: "es", ofType: "lproj"))] {
            if let bundle, let b = Bundle(path: bundle) { EdgeL10n.bundle = b }
            for (variant, config, warnings) in settingsVariants() {
                let view = EdgeSettingsSnapshot(configuration: config, warnings: warnings, accent: yellow)
                    .environment(\.colorScheme, .dark).fixedSize()
                render(view: view, appearance: .darkAqua, backgroundColor: NSColor(white: 0.16, alpha: 1),
                       to: dir.appendingPathComponent("settings-\(variant)-\(code).png"))
            }
        }
        EdgeL10n.bundle = .main
    }

    private static func settingsVariants() -> [(String, EdgeConfiguration, [EdgeWarning])] {
        [
            ("notch", EdgeConfiguration(), []),
            ("corner-warnings", EdgeConfiguration(placement: .bottomLeft, size: .large, display: .named("Studio Display")),
             [.hotCorner(.bottomLeft), .dockAutohide(.bottom)]),
            ("edge-reserved", EdgeConfiguration(placement: .right(position: 0.5), size: .small, display: .pointer),
             [.spotReserved]),
        ]
    }

    static func render<V: View>(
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


/// The settings section inside a grouped form, as it sits in the Settings window.
private struct EdgeSettingsSnapshot: View {
    @State var configuration: EdgeConfiguration
    let warnings: [EdgeWarning]
    let accent: Color

    init(configuration: EdgeConfiguration, warnings: [EdgeWarning], accent: Color) {
        _configuration = State(initialValue: configuration)
        self.warnings = warnings
        self.accent = accent
    }

    var body: some View {
        Form {
            EdgeSettingsSection(configuration: $configuration, warnings: warnings,
                                displayNames: ["Built-in Retina Display", "Studio Display"], accent: accent)
        }
        .formStyle(.grouped)
        .frame(width: 470, height: 560)
    }
}
