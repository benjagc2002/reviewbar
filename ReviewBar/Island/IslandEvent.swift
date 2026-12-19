import Foundation

struct IslandEvent: Identifiable, Equatable, Sendable {
    let id: UUID
    let appID: String
    let appName: String
    let bundleID: String
    let versionString: String
    let previousStatus: ReviewStatus?
    let newStatus: ReviewStatus
    let appStoreConnectURL: URL?
    let isDemoMode: Bool

    init(
        id: UUID = UUID(),
        appID: String,
        appName: String,
        bundleID: String,
        versionString: String,
        previousStatus: ReviewStatus?,
        newStatus: ReviewStatus,
        appStoreConnectURL: URL?,
        isDemoMode: Bool = false
    ) {
        self.id = id
        self.appID = appID
        self.appName = appName
        self.bundleID = bundleID
        self.versionString = versionString
        self.previousStatus = previousStatus
        self.newStatus = newStatus
        self.appStoreConnectURL = appStoreConnectURL
        self.isDemoMode = isDemoMode
    }

    static func from(
        statusChange: StatusChangeEvent,
        item: AppReviewItem?,
        isDemoMode: Bool
    ) -> IslandEvent {
        IslandEvent(
            appID: statusChange.appID,
            appName: statusChange.appName,
            bundleID: item?.bundleID ?? "",
            versionString: statusChange.versionString,
            previousStatus: statusChange.previousStatus,
            newStatus: statusChange.newStatus,
            appStoreConnectURL: item?.appStoreConnectURL
                ?? URL(string: "https://appstoreconnect.apple.com/apps/\(statusChange.appID)/appstore"),
            isDemoMode: isDemoMode
        )
    }

    static func demoApproved(referenceDate: Date = Date()) -> IslandEvent {
        let item = DemoData.approvedIslandItem(referenceDate: referenceDate)
        return IslandEvent(
            appID: item.id,
            appName: item.name,
            bundleID: item.bundleID,
            versionString: item.versionString,
            previousStatus: .inReview,
            newStatus: .ready,
            appStoreConnectURL: item.appStoreConnectURL,
            isDemoMode: true
        )
    }
}
