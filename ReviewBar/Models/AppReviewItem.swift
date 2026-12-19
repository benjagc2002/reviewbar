import Foundation

struct AppStoreVersionSnapshot: Equatable, Hashable, Sendable {
    let id: String
    let versionString: String
    let rawState: String
    let createdDate: Date?
    let stateChangeDate: Date?
    let releaseType: String?
    let platform: String?

    var status: ReviewStatus? {
        ReviewStatus.from(appStoreState: rawState)
    }

    var isInFlight: Bool {
        ReviewStatus.inFlightRawStates.contains(rawState.uppercased())
    }

    var isLive: Bool {
        ReviewStatus.liveRawStates.contains(rawState.uppercased())
    }

    var effectiveSinceDate: Date? {
        stateChangeDate ?? createdDate
    }
}

struct AppReviewItem: Identifiable, Equatable, Hashable, Sendable {
    let id: String
    let name: String
    let bundleID: String
    let versionString: String
    let rawState: String
    let status: ReviewStatus
    let platform: String?
    let releaseType: String?
    let statusSinceDate: Date?
    let hasLiveVersion: Bool
    var iconURL: URL?

    var appStoreConnectURL: URL? {
        URL(string: "https://appstoreconnect.apple.com/apps/\(id)/appstore")
    }
}

enum VersionSelector {
    /// Picks the most relevant version for an app:
    /// 1. Any in-flight version, prioritized by urgency (rejected -> in review -> waiting -> ready -> draft),
    ///    breaking ties by most recent `createdDate`.
    /// 2. Otherwise the most recent live version (`READY_FOR_SALE` / `READY_FOR_DISTRIBUTION`).
    static func selectMostRelevant(from versions: [AppStoreVersionSnapshot]) -> AppStoreVersionSnapshot? {
        let inFlight = versions.filter { $0.isInFlight && $0.status != nil }
        if !inFlight.isEmpty {
            return inFlight.min { lhs, rhs in
                let lhsPriority = lhs.status?.sortPriority ?? Int.max
                let rhsPriority = rhs.status?.sortPriority ?? Int.max
                if lhsPriority != rhsPriority {
                    return lhsPriority < rhsPriority
                }
                return (lhs.createdDate ?? .distantPast) > (rhs.createdDate ?? .distantPast)
            }
        }

        let live = versions.filter(\.isLive)
        return live.max { lhs, rhs in
            (lhs.createdDate ?? .distantPast) < (rhs.createdDate ?? .distantPast)
        }
    }
}

enum AppReviewSorter {
    static func sort(_ items: [AppReviewItem]) -> [AppReviewItem] {
        items.sorted { lhs, rhs in
            if lhs.status != rhs.status {
                return lhs.status < rhs.status
            }
            let lhsDate = lhs.statusSinceDate ?? .distantPast
            let rhsDate = rhs.statusSinceDate ?? .distantPast
            if lhsDate != rhsDate {
                return lhsDate > rhsDate
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    /// Picks the most recently changed app for the popover hero block.
    /// Falls back to urgency order and name when timestamps match or are missing.
    static func mostRecentlyChanged(in items: [AppReviewItem]) -> AppReviewItem? {
        items.min { lhs, rhs in
            let lhsDate = lhs.statusSinceDate ?? .distantPast
            let rhsDate = rhs.statusSinceDate ?? .distantPast
            if lhsDate != rhsDate {
                return lhsDate > rhsDate
            }
            if lhs.status != rhs.status {
                return lhs.status < rhs.status
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }
}

struct MenuBarSummary: Equatable, Sendable {
    let symbolName: String
    let title: String?

    static func make(from items: [AppReviewItem]) -> MenuBarSummary {
        let rejectedCount = items.count { $0.status == .rejected }
        if rejectedCount > 0 {
            return MenuBarSummary(
                symbolName: "exclamationmark.circle",
                title: "\(rejectedCount) rejected"
            )
        }

        let inReviewCount = items.count { $0.status == .inReview }
        if inReviewCount > 0 {
            return MenuBarSummary(
                symbolName: "eye",
                title: "\(inReviewCount) in review"
            )
        }

        let waitingCount = items.count { $0.status == .waiting }
        if waitingCount > 0 {
            return MenuBarSummary(
                symbolName: "clock",
                title: waitingCount == 1 ? "Waiting" : "\(waitingCount) waiting"
            )
        }

        let readyCount = items.count { $0.status == .ready }
        if readyCount > 0 {
            return MenuBarSummary(
                symbolName: "checkmark.circle",
                title: readyCount == 1 ? "Ready" : "\(readyCount) ready"
            )
        }

        return MenuBarSummary(symbolName: "checkmark.seal", title: nil)
    }
}

enum RelativeTimeFormatter {
    static func compactElapsed(from date: Date?, now: Date = Date()) -> String? {
        guard let date else { return nil }
        let interval = max(0, now.timeIntervalSince(date))

        if interval < 60 {
            return "just now"
        } else if interval < 3600 {
            let minutes = Int(interval / 60)
            return "\(minutes)m"
        } else if interval < 86_400 {
            let hours = Int(interval / 3600)
            return "\(hours)h"
        } else {
            let days = Int(interval / 86_400)
            return "\(days)d"
        }
    }

    static func sinceText(from date: Date?, now: Date = Date()) -> String? {
        guard let date else { return nil }
        let interval = max(0, now.timeIntervalSince(date))

        if interval < 60 {
            return "since just now"
        } else if interval < 3600 {
            let minutes = Int(interval / 60)
            return "since \(minutes)m ago"
        } else if interval < 86_400 {
            let hours = Int(interval / 3600)
            return "since \(hours)h ago"
        } else {
            let days = Int(interval / 86_400)
            return "since \(days)d ago"
        }
    }

    static func updatedText(from date: Date?, now: Date = Date()) -> String {
        guard let date else { return "Not updated yet" }
        let interval = max(0, now.timeIntervalSince(date))

        if interval < 60 {
            return "Updated just now"
        } else if interval < 3600 {
            let minutes = Int(interval / 60)
            return "Updated \(minutes) min ago"
        } else if interval < 86_400 {
            let hours = Int(interval / 3600)
            return hours == 1 ? "Updated 1 hr ago" : "Updated \(hours) hr ago"
        } else {
            let days = Int(interval / 86_400)
            return days == 1 ? "Updated 1 day ago" : "Updated \(days) days ago"
        }
    }
}
