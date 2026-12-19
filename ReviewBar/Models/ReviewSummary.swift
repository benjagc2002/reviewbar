import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

/// Which colour the edge readout wears.
enum ReviewTint: Equatable, Sendable {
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
}

/// "live/total", the live fraction, a few counts and the tint.
struct ReviewSummary: Equatable, Sendable {
    var live: Int
    var total: Int
    var rejected: Int
    var inReview: Int
    var inFlight: Int
    var tint: ReviewTint

    var fraction: Double { total > 0 ? Double(live) / Double(total) : 0 }
    var valueText: String { "\(live)/\(total)" }
    var needsAttention: Bool { rejected > 0 }

    static let brandYellow = Color(hex: 0xFFD60A)
    static let alertRed = Color(hex: 0xFF453A)

    static func make(from statuses: [ReviewStatus]) -> ReviewSummary {
        let live = statuses.filter { $0 == .live }.count
        let rejected = statuses.filter { $0 == .rejected }.count
        let inReview = statuses.filter { $0 == .inReview }.count
        let inFlight = statuses.filter { $0.isInFlight }.count
        let tint: ReviewTint
        if rejected > 0 {
            tint = .rejected
        } else if !statuses.isEmpty, statuses.allSatisfy({ !$0.isInFlight }) {
            tint = .allLive
        } else {
            tint = .identity
        }
        return ReviewSummary(live: live, total: statuses.count, rejected: rejected, inReview: inReview,
                             inFlight: inFlight, tint: tint)
    }

    /// One short, localized status line: the most urgent thing first.
    var statusLine: String {
        if rejected > 0 { return String(format: NSLocalizedString("reviewbar.edge.rejected", comment: ""), rejected) }
        if inReview > 0 { return String(format: NSLocalizedString("reviewbar.edge.inReview", comment: ""), inReview) }
        if inFlight > 0 { return String(format: NSLocalizedString("reviewbar.edge.inFlight", comment: ""), inFlight) }
        return NSLocalizedString(total > 0 ? "reviewbar.edge.allLive" : "reviewbar.edge.none", comment: "")
    }
}
