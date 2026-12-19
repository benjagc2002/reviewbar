import Foundation

/// Headless refresh: `ReviewBar -refreshStatus` loads the credentials from the Keychain, fetches the current review
/// states, writes `~/Library/Application Support/ReviewBar/status.json` and exits, without opening a window, the
/// notch island, an edge panel or a menu-bar item, and without sending notifications. Meant for companion tools that
/// read the status file.
///
/// Exit code: 0 when the status file was refreshed, 1 when there are no credentials or the fetch failed.
@MainActor
enum HeadlessRefresh {
    private struct SilentNotifier: StatusNotifying {
        func requestAuthorization() async -> Bool { false }
        func notify(events: [StatusChangeEvent]) async {}
    }

    static func isRequested(arguments: [String] = CommandLine.arguments) -> Bool {
        arguments.contains("-refreshStatus")
    }

    static func exitCode(for outcome: ReviewStore.RefreshOutcome) -> Int32 {
        outcome == .succeeded ? 0 : 1
    }

    /// Refreshes `store` once and returns the process exit code.
    static func run(store: ReviewStore) async -> Int32 {
        await store.refresh()
        return exitCode(for: store.lastRefreshOutcome)
    }

    static func runIfRequested(arguments: [String] = CommandLine.arguments) {
        guard isRequested(arguments: arguments) else { return }
        let store = ReviewStore(notifier: SilentNotifier(), isDemoMode: false, startBackgroundWork: false)
        var code: Int32?
        Task { @MainActor in
            code = await run(store: store)
        }
        // The SwiftUI scene has not started yet; spin the main run loop until the refresh is done.
        while code == nil {
            RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.1))
        }
        let result = code ?? 1
        if result != 0 {
            let reason = store.errorMessage ?? "no App Store Connect credentials"
            FileHandle.standardError.write(Data("Refresh failed: \(reason)\n".utf8))
        } else {
            print("Status refreshed.")
        }
        exit(result)
    }
}
