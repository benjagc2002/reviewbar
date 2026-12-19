import Foundation

enum ReviewStatus: String, CaseIterable, Codable, Sendable, Comparable {
    case rejected
    case inReview
    case waiting
    case ready
    case draft
    case live

    /// Popover sort priority: rejected, in review, waiting, ready, draft, live.
    var sortPriority: Int {
        switch self {
        case .rejected: 0
        case .inReview: 1
        case .waiting: 2
        case .ready: 3
        case .draft: 4
        case .live: 5
        }
    }

    var label: String {
        switch self {
        case .waiting: "Waiting"
        case .inReview: "In Review"
        case .ready: "Ready"
        case .live: "Live"
        case .rejected: "Rejected"
        case .draft: "Draft"
        }
    }

    var detailedLabel: String {
        switch self {
        case .ready: "Ready (pending release)"
        default: label
        }
    }

    /// Concise status headline used inside the notch island and hero summary.
    var islandHeadline: String {
        switch self {
        case .ready: "Approved · Ready to release"
        case .waiting: "Waiting for Review"
        case .inReview: "In Review"
        case .live: "Ready for Sale"
        case .rejected: "Rejected"
        case .draft: "Prepare for Submission"
        }
    }

    /// Progress fraction along the App Store review pipeline (0.0...1.0).
    /// - prepare (.draft): 0.15
    /// - waiting (.waiting): 0.35
    /// - in review (.inReview): 0.70
    /// - pending release (.ready): 0.90
    /// - ready for sale (.live): 1.00
    /// - rejected (.rejected): 1.00 (full red ring)
    var pipelineFraction: Double {
        switch self {
        case .draft: 0.15
        case .waiting: 0.35
        case .inReview: 0.7
        case .ready: 0.9
        case .live: 1.0
        case .rejected: 1.0
        }
    }

    /// Pipeline step ("3/5") or "!" for rejected, displayed alongside status rings.
    var stageReadout: String {
        switch self {
        case .draft: "1/5"
        case .waiting: "2/5"
        case .inReview: "3/5"
        case .ready: "4/5"
        case .live: "5/5"
        case .rejected: "!"
        }
    }

    /// SF Symbol rendered inside the island's animated status ring.
    var ringSymbolName: String {
        switch self {
        case .ready, .live: "checkmark"
        case .rejected: "exclamationmark"
        case .inReview: "eye"
        case .waiting: "clock"
        case .draft: "pencil"
        }
    }

    var isInFlight: Bool {
        self != .live
    }

    static func < (lhs: ReviewStatus, rhs: ReviewStatus) -> Bool {
        lhs.sortPriority < rhs.sortPriority
    }

    /// Raw App Store Connect states that represent an in-flight version.
    static let inFlightRawStates: Set<String> = [
        "WAITING_FOR_REVIEW",
        "WAITING_FOR_EXPORT_COMPLIANCE",
        "IN_EXPORT_COMPLIANCE_REVIEW",
        "IN_REVIEW",
        "PENDING_DEVELOPER_RELEASE",
        "PENDING_APPLE_RELEASE",
        "PROCESSING_FOR_APP_STORE",
        "PROCESSING_FOR_DISTRIBUTION",
        "REJECTED",
        "METADATA_REJECTED",
        "DEVELOPER_REJECTED",
        "INVALID_BINARY",
        "PREPARE_FOR_SUBMISSION"
    ]

    /// Raw App Store Connect states that represent a live version on the App Store.
    static let liveRawStates: Set<String> = [
        "READY_FOR_SALE",
        "READY_FOR_DISTRIBUTION",
        "PREORDER_READY_FOR_SALE"
    ]

    /// Maps an App Store Connect `appStoreState` string to a human-facing `ReviewStatus`.
    /// Returns `nil` for obsolete or removed states (such as `REPLACED_WITH_NEW_VERSION`).
    static func from(appStoreState: String) -> ReviewStatus? {
        switch appStoreState.uppercased() {
        case "WAITING_FOR_REVIEW",
             "WAITING_FOR_EXPORT_COMPLIANCE",
             "IN_EXPORT_COMPLIANCE_REVIEW":
            return .waiting
        case "IN_REVIEW":
            return .inReview
        case "PENDING_DEVELOPER_RELEASE",
             "PENDING_APPLE_RELEASE",
             "PROCESSING_FOR_APP_STORE",
             "PROCESSING_FOR_DISTRIBUTION":
            return .ready
        case "READY_FOR_SALE",
             "READY_FOR_DISTRIBUTION",
             "PREORDER_READY_FOR_SALE":
            return .live
        case "REJECTED",
             "METADATA_REJECTED",
             "DEVELOPER_REJECTED",
             "INVALID_BINARY":
            return .rejected
        case "PREPARE_FOR_SUBMISSION":
            return .draft
        default:
            return nil
        }
    }
}
