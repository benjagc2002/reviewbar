import Foundation

struct StoredAppState: Codable, Equatable, Sendable {
    let rawState: String
    let status: ReviewStatus
    let versionString: String
    let changedAt: Date?
}

struct StatusChangeEvent: Equatable, Sendable {
    let appID: String
    let appName: String
    let versionString: String
    let previousStatus: ReviewStatus
    let newStatus: ReviewStatus

    var notificationTitle: String {
        "\(appName) \(versionString)"
    }

    var notificationBody: String {
        "Status changed from \(previousStatus.label) to \(newStatus.detailedLabel)."
    }
}

struct StateChangeResult: Equatable, Sendable {
    let events: [StatusChangeEvent]
    let updatedStates: [String: StoredAppState]
    let enrichedItems: [AppReviewItem]
}

enum StateChangeDetector {
    /// Compares newly fetched items against previously stored states.
    /// - First observation for an app establishes the baseline without emitting a notification.
    /// - Status transitions emit a `StatusChangeEvent` and stamp `changedAt` so the UI can show
    ///   when the state changed.
    static func detect(
        previous: [String: StoredAppState],
        current: [AppReviewItem],
        now: Date = Date()
    ) -> StateChangeResult {
        var events: [StatusChangeEvent] = []
        var updatedStates = previous
        var enrichedItems: [AppReviewItem] = []
        enrichedItems.reserveCapacity(current.count)

        for item in current {
            var enriched = item

            if let prior = previous[item.id] {
                if prior.status != item.status {
                    events.append(
                        StatusChangeEvent(
                            appID: item.id,
                            appName: item.name,
                            versionString: item.versionString,
                            previousStatus: prior.status,
                            newStatus: item.status
                        )
                    )
                    updatedStates[item.id] = StoredAppState(
                        rawState: item.rawState,
                        status: item.status,
                        versionString: item.versionString,
                        changedAt: now
                    )
                    enriched = AppReviewItem(
                        id: item.id,
                        name: item.name,
                        bundleID: item.bundleID,
                        versionString: item.versionString,
                        rawState: item.rawState,
                        status: item.status,
                        platform: item.platform,
                        releaseType: item.releaseType,
                        statusSinceDate: now,
                        hasLiveVersion: item.hasLiveVersion,
                        iconURL: item.iconURL
                    )
                } else if prior.versionString != item.versionString {
                    updatedStates[item.id] = StoredAppState(
                        rawState: item.rawState,
                        status: item.status,
                        versionString: item.versionString,
                        changedAt: nil
                    )
                } else {
                    if let observedChange = prior.changedAt {
                        enriched = AppReviewItem(
                            id: item.id,
                            name: item.name,
                            bundleID: item.bundleID,
                            versionString: item.versionString,
                            rawState: item.rawState,
                            status: item.status,
                            platform: item.platform,
                            releaseType: item.releaseType,
                            statusSinceDate: observedChange,
                            hasLiveVersion: item.hasLiveVersion,
                            iconURL: item.iconURL
                        )
                    }
                    updatedStates[item.id] = StoredAppState(
                        rawState: item.rawState,
                        status: item.status,
                        versionString: item.versionString,
                        changedAt: prior.changedAt
                    )
                }
            } else {
                updatedStates[item.id] = StoredAppState(
                    rawState: item.rawState,
                    status: item.status,
                    versionString: item.versionString,
                    changedAt: nil
                )
            }

            enrichedItems.append(enriched)
        }

        return StateChangeResult(
            events: events,
            updatedStates: updatedStates,
            enrichedItems: AppReviewSorter.sort(enrichedItems)
        )
    }
}

/// Persists ONLY last-known app states (keyed by app ID) in UserDefaults. Never stores credentials.
struct StatePersistence: Sendable {
    private let suiteName: String?
    private let storageKey: String

    init(
        suiteName: String? = nil,
        storageKey: String = "reviewbar.lastKnownAppStates"
    ) {
        self.suiteName = suiteName
        self.storageKey = storageKey
    }

    private var defaults: UserDefaults {
        if let suiteName, let suite = UserDefaults(suiteName: suiteName) {
            return suite
        }
        return .standard
    }

    func load() -> [String: StoredAppState] {
        guard let data = defaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([String: StoredAppState].self, from: data)
        else {
            return [:]
        }
        return decoded
    }

    func save(_ states: [String: StoredAppState]) {
        guard let data = try? JSONEncoder().encode(states) else { return }
        defaults.set(data, forKey: storageKey)
    }

    func clear() {
        defaults.removeObject(forKey: storageKey)
    }
}
