import Foundation

/// The four stations of the "road to the store" track.
enum StoreStage: Int, CaseIterable, Sendable {
    case submitted
    case inReview
    case ready
    case onSale

    var title: String {
        switch self {
        case .submitted: "Submitted"
        case .inReview: "In review"
        case .ready: "Ready"
        case .onSale: "On sale"
        }
    }

    /// Maps a status onto a stage. Drafts have not been submitted, so they stay off the track.
    static func stage(for status: ReviewStatus) -> StoreStage? {
        switch status {
        case .waiting: .submitted
        case .inReview, .rejected: .inReview
        case .ready: .ready
        case .live: .onSale
        case .draft: nil
        }
    }

    /// Horizontal position (0...1) of a dot: the center of its column.
    var position: Double {
        (Double(rawValue) + 0.5) / Double(Self.allCases.count)
    }
}

struct TrackRow: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let versionString: String
    let status: ReviewStatus
    let stage: StoreStage
    let since: Date?

    var position: Double { stage.position }

    /// Past this point the label flips to the left of the dot so it stays inside the panel.
    var labelOnLeft: Bool { position > 0.7 }
}

enum RoadToStore {
    static let maxRows = 5

    /// Apps that are on their way to the store (everything except on sale and drafts),
    /// furthest-along first, rejected ahead of its peers. Capped at `maxRows`.
    static func rows(from items: [AppReviewItem], limit: Int = maxRows) -> [TrackRow] {
        let rows: [TrackRow] = items.compactMap { item in
            guard item.status != .live, let stage = StoreStage.stage(for: item.status) else { return nil }
            return TrackRow(
                id: item.id,
                name: item.name,
                versionString: item.versionString,
                status: item.status,
                stage: stage,
                since: item.statusSinceDate
            )
        }
        let sorted = rows.sorted { lhs, rhs in
            if (lhs.status == .rejected) != (rhs.status == .rejected) { return lhs.status == .rejected }
            if lhs.stage != rhs.stage { return lhs.stage.rawValue > rhs.stage.rawValue }
            return (lhs.since ?? .distantPast) > (rhs.since ?? .distantPast)
        }
        return Array(sorted.prefix(limit))
    }

    static func rejectedItems(in items: [AppReviewItem]) -> [AppReviewItem] {
        items.filter { $0.status == .rejected }
    }

    /// Where "View reason" / "Open App Store Connect" lands.
    static func destination(for item: AppReviewItem) -> URL {
        item.appStoreConnectURL ?? URL(string: "https://appstoreconnect.apple.com/apps")!
    }
}
