import Foundation

enum DemoData {
    static func isDemoLaunch(
        arguments: [String] = CommandLine.arguments,
        defaults: UserDefaults = .standard
    ) -> Bool {
        if defaults.bool(forKey: "demo") {
            return true
        }
        if arguments.contains("--demo") {
            return true
        }
        if let index = arguments.firstIndex(of: "-demo"), index + 1 < arguments.count {
            let value = arguments[index + 1].lowercased()
            return value == "yes" || value == "true" || value == "1"
        }
        return false
    }

    static func isIslandDemoLaunch(
        arguments: [String] = CommandLine.arguments,
        defaults: UserDefaults = .standard
    ) -> Bool {
        if defaults.bool(forKey: "island") {
            return true
        }
        return arguments.contains("-island") || arguments.contains("--island")
    }

    static func approvedIslandItem(referenceDate: Date = Date()) -> AppReviewItem {
        AppReviewItem(
            id: "demo-tallies",
            name: "Tallies",
            bundleID: "com.example.tallies",
            versionString: "1.1",
            rawState: "PENDING_DEVELOPER_RELEASE",
            status: .ready,
            platform: "IOS",
            releaseType: "MANUAL",
            statusSinceDate: referenceDate,
            hasLiveVersion: false,
            iconURL: nil
        )
    }

    static func items(referenceDate: Date = Date()) -> [AppReviewItem] {
        let rawItems = [
            AppReviewItem(
                id: "demo-lumen",
                name: "Lumen",
                bundleID: "com.example.lumen",
                versionString: "1.6.5",
                rawState: "IN_REVIEW",
                status: .inReview,
                platform: "IOS",
                releaseType: "AFTER_APPROVAL",
                statusSinceDate: referenceDate.addingTimeInterval(-42 * 60),
                hasLiveVersion: false,
                iconURL: nil
            ),
            AppReviewItem(
                id: "demo-fjord",
                name: "Fjord",
                bundleID: "com.example.fjord",
                versionString: "2.0",
                rawState: "WAITING_FOR_REVIEW",
                status: .waiting,
                platform: "MAC_OS",
                releaseType: "MANUAL",
                statusSinceDate: referenceDate.addingTimeInterval(-5 * 3600),
                hasLiveVersion: false,
                iconURL: nil
            ),
            AppReviewItem(
                id: "demo-tallies",
                name: "Tallies",
                bundleID: "com.example.tallies",
                versionString: "1.1",
                rawState: "PENDING_DEVELOPER_RELEASE",
                status: .ready,
                platform: "IOS",
                releaseType: "MANUAL",
                statusSinceDate: referenceDate.addingTimeInterval(-2 * 3600),
                hasLiveVersion: false,
                iconURL: nil
            ),
            AppReviewItem(
                id: "demo-orbit-notes",
                name: "Orbit Notes",
                bundleID: "com.example.orbitnotes",
                versionString: "1.0",
                rawState: "REJECTED",
                status: .rejected,
                platform: "IOS",
                releaseType: "AFTER_APPROVAL",
                statusSinceDate: referenceDate.addingTimeInterval(-18 * 60),
                hasLiveVersion: false,
                iconURL: nil
            ),
            AppReviewItem(
                id: "demo-meridian", name: "Meridian", bundleID: "com.example.meridian", versionString: "3.2.1",
                rawState: "READY_FOR_SALE", status: .live, platform: "IOS", releaseType: "AFTER_APPROVAL",
                statusSinceDate: referenceDate.addingTimeInterval(-3 * 86_400), hasLiveVersion: true, iconURL: nil
            ),
            AppReviewItem(
                id: "demo-kite", name: "Kite", bundleID: "com.example.kite", versionString: "1.4",
                rawState: "READY_FOR_SALE", status: .live, platform: "IOS", releaseType: "AFTER_APPROVAL",
                statusSinceDate: referenceDate.addingTimeInterval(-9 * 86_400), hasLiveVersion: true, iconURL: nil
            ),
            AppReviewItem(
                id: "demo-basil", name: "Basil", bundleID: "com.example.basil", versionString: "2.1.3",
                rawState: "READY_FOR_SALE", status: .live, platform: "MAC_OS", releaseType: "MANUAL",
                statusSinceDate: referenceDate.addingTimeInterval(-21 * 86_400), hasLiveVersion: true, iconURL: nil
            )
        ]

        return AppReviewSorter.sort(rawItems)
    }
}
