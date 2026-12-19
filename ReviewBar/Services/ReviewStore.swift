import AppKit
import Foundation
import Observation
import os

enum PollInterval: Int, CaseIterable, Identifiable, Sendable {
    case five = 5
    case ten = 10
    case thirty = 30

    var id: Int { rawValue }

    var label: String {
        "\(rawValue) min"
    }
}

@Observable
@MainActor
final class ReviewStore {
    private static let logger = Logger(subsystem: "io.github.benjagc2002.reviewbar", category: "store")

    private enum DefaultsKey {
        static let appearanceMode = "reviewbar.appearanceMode"
        static let pollIntervalMinutes = "reviewbar.pollIntervalMinutes"
        static let notificationsEnabled = "reviewbar.notificationsEnabled"
        static let islandEnabled = "reviewbar.islandEnabled"
    }

    private let keychain: any CredentialsStoring
    private let client: AppStoreConnectClient
    private let iconFetcher: IconFetcher
    private let statePersistence: StatePersistence
    private let notifier: any StatusNotifying
    private let islandPresenter: (any IslandPresenting)?
    private let companionExport: CompanionExport
    private let defaults: UserDefaults
    private let startBackgroundWork: Bool

    private var pollingTask: Task<Void, Never>?
    private var wakeObserverTask: Task<Void, Never>?
    private var iconTask: Task<Void, Never>?

    let isDemoMode: Bool

    var items: [AppReviewItem] = []
    var iconImages: [String: NSImage] = [:]
    var isLoading: Bool = false
    var lastUpdated: Date?
    var errorMessage: String?
    var isConfigured: Bool = false

    /// How the last `refresh` ended; the headless `-refreshStatus` mode maps it to an exit code.
    enum RefreshOutcome: Equatable, Sendable {
        case none
        case succeeded
        case noCredentials
        case failed
    }
    private(set) var lastRefreshOutcome: RefreshOutcome = .none

    var appearanceMode: AppearanceMode {
        didSet {
            defaults.set(appearanceMode.rawValue, forKey: DefaultsKey.appearanceMode)
        }
    }

    var pollInterval: PollInterval {
        didSet {
            defaults.set(pollInterval.rawValue, forKey: DefaultsKey.pollIntervalMinutes)
            if !isDemoMode && isConfigured {
                restartPolling()
            }
        }
    }

    var notificationsEnabled: Bool {
        didSet {
            defaults.set(notificationsEnabled, forKey: DefaultsKey.notificationsEnabled)
            if notificationsEnabled && !isDemoMode {
                Task {
                    _ = await notifier.requestAuthorization()
                }
            }
        }
    }

    var islandEnabled: Bool {
        didSet {
            defaults.set(islandEnabled, forKey: DefaultsKey.islandEnabled)
        }
    }

    var menuBarSummary: MenuBarSummary {
        MenuBarSummary.make(from: items)
    }

    init(
        keychain: any CredentialsStoring = KeychainStore(),
        client: AppStoreConnectClient = AppStoreConnectClient(),
        iconFetcher: IconFetcher = IconFetcher(),
        statePersistence: StatePersistence = StatePersistence(),
        notifier: any StatusNotifying = UserNotificationService(),
        islandPresenter: (any IslandPresenting)? = nil,
        companionExport: CompanionExport = CompanionExport(),
        defaults: UserDefaults = .standard,
        isDemoMode: Bool = DemoData.isDemoLaunch(),
        startBackgroundWork: Bool = true
    ) {
        self.keychain = keychain
        self.client = client
        self.iconFetcher = iconFetcher
        self.statePersistence = statePersistence
        self.notifier = notifier
        self.islandPresenter = islandPresenter
        self.companionExport = companionExport
        self.defaults = defaults
        self.isDemoMode = isDemoMode
        self.startBackgroundWork = startBackgroundWork

        let savedAppearance = defaults.string(forKey: DefaultsKey.appearanceMode)
            .flatMap(AppearanceMode.init(rawValue:)) ?? .automatic
        self.appearanceMode = savedAppearance

        let savedMinutes = defaults.integer(forKey: DefaultsKey.pollIntervalMinutes)
        self.pollInterval = PollInterval(rawValue: savedMinutes) ?? .ten

        if defaults.object(forKey: DefaultsKey.notificationsEnabled) != nil {
            self.notificationsEnabled = defaults.bool(forKey: DefaultsKey.notificationsEnabled)
        } else {
            self.notificationsEnabled = true
        }

        if defaults.object(forKey: DefaultsKey.islandEnabled) != nil {
            self.islandEnabled = defaults.bool(forKey: DefaultsKey.islandEnabled)
        } else {
            self.islandEnabled = true
        }

        if isDemoMode {
            let now = Date()
            self.items = DemoData.items(referenceDate: now)
            self.lastUpdated = now
            self.isConfigured = true
        } else {
            bootstrapLiveMode()
        }
    }

    func stop() {
        pollingTask?.cancel()
        pollingTask = nil
        wakeObserverTask?.cancel()
        wakeObserverTask = nil
        iconTask?.cancel()
        iconTask = nil
    }

    func loadSavedCredentials() -> Credentials? {
        guard !isDemoMode else { return nil }
        do {
            return try keychain.load()
        } catch {
            Self.logger.error("Failed to read Keychain credentials: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    func saveCredentials(_ credentials: Credentials) throws {
        guard credentials.isComplete else {
            throw JWTError.invalidCredentials
        }
        // Validate private key format before storing.
        _ = try JWTGenerator.generate(credentials: credentials)
        try keychain.save(credentials)

        isConfigured = true
        errorMessage = nil

        if notificationsEnabled {
            Task {
                _ = await notifier.requestAuthorization()
            }
        }

        restartPolling()
        Task {
            await refresh()
        }
    }

    func clearCredentials() throws {
        try keychain.delete()
        pollingTask?.cancel()
        pollingTask = nil
        iconTask?.cancel()
        iconTask = nil
        statePersistence.clear()

        isConfigured = false
        items = []
        iconImages = [:]
        lastUpdated = nil
        errorMessage = nil
    }

    func testConnection(credentials: Credentials) async throws -> Int {
        try await client.testConnection(credentials: credentials)
    }

    func refresh() async {
        if isDemoMode {
            let now = Date()
            items = DemoData.items(referenceDate: now)
            lastUpdated = now
            errorMessage = nil
            return
        }

        guard !isLoading else { return }

        let credentials: Credentials?
        do {
            credentials = try keychain.load()
        } catch {
            errorMessage = error.localizedDescription
            lastRefreshOutcome = .failed
            return
        }

        guard let credentials, credentials.isComplete else {
            lastRefreshOutcome = .noCredentials
            isConfigured = false
            items = []
            return
        }

        isConfigured = true
        isLoading = true
        defer { isLoading = false }

        do {
            let fetched = try await client.fetchAppReviews(credentials: credentials)
            let previousStates = statePersistence.load()
            let result = StateChangeDetector.detect(
                previous: previousStates,
                current: fetched,
                now: Date()
            )
            statePersistence.save(result.updatedStates)

            items = result.enrichedItems
            lastUpdated = Date()
            errorMessage = nil
            lastRefreshOutcome = .succeeded
            try? companionExport.write(result.enrichedItems)

            if notificationsEnabled && !result.events.isEmpty {
                await notifier.notify(events: result.events)
            }

            if islandEnabled && !result.events.isEmpty {
                let itemsByID = Dictionary(uniqueKeysWithValues: result.enrichedItems.map { ($0.id, $0) })
                let islandEvents = result.events.map { event in
                    IslandEvent.from(
                        statusChange: event,
                        item: itemsByID[event.appID],
                        isDemoMode: isDemoMode
                    )
                }
                islandPresenter?.present(
                    events: islandEvents,
                    iconImages: iconImages,
                    duration: IslandAutoDismissLogic.defaultDuration
                )
            }

            if startBackgroundWork {
                fetchIconsForLiveApps(result.enrichedItems)
            }
        } catch {
            Self.logger.error("Refresh failed: \(error.localizedDescription, privacy: .public)")
            errorMessage = error.localizedDescription
            lastRefreshOutcome = .failed
        }
    }

    private func bootstrapLiveMode() {
        let existing = loadSavedCredentials()
        isConfigured = existing?.isComplete == true

        guard startBackgroundWork else { return }
        startWakeObserver()

        if isConfigured {
            restartPolling()
            Task {
                await refresh()
            }
        }
    }

    private func restartPolling() {
        pollingTask?.cancel()
        let intervalSeconds = pollInterval.rawValue * 60

        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(intervalSeconds))
                } catch {
                    return
                }
                guard let self, !Task.isCancelled else { return }
                await self.refresh()
            }
        }
    }

    private func startWakeObserver() {
        wakeObserverTask?.cancel()
        wakeObserverTask = Task { [weak self] in
            let stream = NSWorkspace.shared.notificationCenter.notifications(
                named: NSWorkspace.didWakeNotification
            )
            for await _ in stream {
                guard !Task.isCancelled else { return }
                // Allow network interfaces a brief moment to reconnect after wake.
                try? await Task.sleep(for: .seconds(4))
                guard let self, !Task.isCancelled, self.isConfigured else { continue }
                await self.refresh()
            }
        }
    }

    private func fetchIconsForLiveApps(_ currentItems: [AppReviewItem]) {
        iconTask?.cancel()
        let candidates = currentItems.filter { $0.hasLiveVersion && !$0.bundleID.isEmpty }
        guard !candidates.isEmpty else { return }

        let fetcher = iconFetcher
        iconTask = Task { [weak self] in
            for item in candidates {
                guard !Task.isCancelled else { return }
                if self?.iconImages[item.bundleID] != nil {
                    continue
                }
                guard let url = await fetcher.artworkURL(forBundleID: item.bundleID),
                      let data = await fetcher.imageData(for: url),
                      let image = NSImage(data: data)
                else {
                    continue
                }
                guard let self, !Task.isCancelled else { return }
                self.iconImages[item.bundleID] = image
                self.islandPresenter?.updateIcons(self.iconImages)
            }
        }
    }
}
