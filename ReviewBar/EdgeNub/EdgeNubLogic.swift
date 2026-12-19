import CoreGraphics
import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

/// Which colour the nub (resting line, ring, tile symbol, dots) wears.
enum NubTint: Equatable, Sendable {
    /// Reviews identity yellow: something is still in flight.
    case identity
    /// At least one app is rejected.
    case rejected
    /// Nothing is in flight: every app is live.
    case allLive

    var color: Color {
        switch self {
        case .identity: Color(hex: 0xFFD60A)
        case .rejected: Color(hex: 0xFF453A)
        case .allLive: Color(hex: 0x30D158)
        }
    }

    /// Top / bottom stops of the vertical gradient on the tile's symbol.
    var symbolGradient: [Color] {
        switch self {
        case .identity: [Color(hex: 0xFFD84A), Color(hex: 0xF5B400)]
        case .rejected: [Color(hex: 0xFF6B60), Color(hex: 0xE0352B)]
        case .allLive: [Color(hex: 0x4BE07A), Color(hex: 0x22B04A)]
        }
    }
}

/// What the nub shows: "live/total", the live fraction and the tint.
struct NubSummary: Equatable, Sendable {
    var live: Int
    var total: Int
    var tint: NubTint

    var fraction: Double { total > 0 ? Double(live) / Double(total) : 0 }
    var valueText: String { "\(live)/\(total)" }

    static func make(from statuses: [ReviewStatus]) -> NubSummary {
        let live = statuses.filter { $0 == .live }.count
        let tint: NubTint
        if statuses.contains(.rejected) {
            tint = .rejected
        } else if !statuses.isEmpty, statuses.allSatisfy({ !$0.isInFlight }) {
            tint = .allLive
        } else {
            tint = .identity
        }
        return NubSummary(live: live, total: statuses.count, tint: tint)
    }
}

/// Dial and ReviewBar share the right screen edge; when Dial runs, ReviewBar's nub steps aside.
enum DialPresence {
    static let dialBundleID = "io.github.benjagc2002.dial"

    static func isRunning(bundleIDs: [String?]) -> Bool {
        bundleIDs.contains { $0 == dialBundleID }
    }

    static func shouldShowNub(showEdgeTab: Bool, dialRunning: Bool) -> Bool {
        showEdgeTab && !dialRunning
    }
}

/// Fixed metrics of the edge nub, in points.
enum NubMetrics {
    static let open = BulgeGeometry.standard
    static let collapsed = BulgeGeometry.collapsed
    /// Once open, the silhouette grown by this much still counts as "on the nub" (no flicker at the rim).
    static let openSlack: CGFloat = 1.08
    /// While collapsed, a strip this deep along the screen edge, this tall, opens the nub.
    static let hotZoneDepth: CGFloat = 6
    static let hotZoneHalfHeight: CGFloat = 70
    /// Default vertical position (0 = top, 1 = bottom): keeps clear of Dial (50 %) and IndieMRR (70 %).
    static let defaultVerticalPosition: Double = 0.3
    static let closeDelay: TimeInterval = 0.45

    static let readoutInset: CGFloat = 35
    static let readoutDrop: CGFloat = 20
    static let glassClear: CGFloat = 0.46
    static let glassSolid: CGFloat = 0.88
    static let ringSide: CGFloat = 50
    static let ringWidth: CGFloat = 3
    static let tileSide: CGFloat = 36
    static let dots = 10

    static var windowSize: CGSize {
        CGSize(width: (open.radius + 12).rounded(.up), height: (2 * open.filletOffsetY).rounded(.up) + 6)
    }

    /// The point on the screen edge, vertically centred, in window (y-down) coordinates.
    static var edgePoint: CGPoint { CGPoint(x: windowSize.width, y: windowSize.height / 2) }

    /// Does a window-local point open (or keep open) the nub?
    static func pointerHits(_ p: CGPoint, open isOpen: Bool) -> Bool {
        if isOpen { return open.contains(p, edge: edgePoint, scale: openSlack) }
        let depth = edgePoint.x - p.x
        return depth >= 0 && depth <= hotZoneDepth && abs(p.y - edgePoint.y) <= hotZoneHalfHeight
    }

    /// Panel origin y (AppKit, bottom-left) for a vertical position, with an 8 pt margin top and bottom.
    static func panelOriginY(screenFrame: CGRect, verticalPosition: Double) -> CGFloat {
        let margin: CGFloat = 8
        let free = screenFrame.height - windowSize.height - 2 * margin
        let v = CGFloat(min(1, max(0, verticalPosition)))
        return screenFrame.maxY - margin - windowSize.height - free * v
    }
}

extension NubSummary {
    /// "3/5" → "0/0": the starting frame of the roll-up.
    static func zeroed(_ text: String) -> String {
        String(text.map { $0.isNumber ? "0" : $0 })
    }
}
