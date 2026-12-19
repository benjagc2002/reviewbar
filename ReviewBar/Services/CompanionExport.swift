import Foundation

/// Writes a small, non-secret summary of the latest review states to
/// `~/Library/Application Support/ReviewBar/status.json` for companion tools (widgets, scripts, other menu-bar apps).
/// Only app names, version strings and status labels: no credentials, no App Store Connect IDs.
struct CompanionExport: Sendable {
    struct App: Codable, Equatable, Sendable {
        let name: String
        let version: String
        let status: String
        let label: String
        let since: Date?
    }

    struct Payload: Codable, Equatable, Sendable {
        let schemaVersion: Int
        let generatedAt: Date
        let apps: [App]
    }

    let fileURL: URL

    init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            self.fileURL = appSupport.appendingPathComponent("ReviewBar", isDirectory: true)
                .appendingPathComponent("status.json")
        }
    }

    static func payload(from items: [AppReviewItem], now: Date) -> Payload {
        Payload(schemaVersion: 1, generatedAt: now, apps: AppReviewSorter.sort(items).map {
            App(name: $0.name, version: $0.versionString, status: $0.status.rawValue,
                label: $0.status.label, since: $0.statusSinceDate)
        })
    }

    func write(_ items: [AppReviewItem], now: Date = Date()) throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(Self.payload(from: items, now: now)).write(to: fileURL, options: .atomic)
    }
}
