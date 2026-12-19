import SwiftUI

@main
struct ReviewBarApp: App {
    @State private var store: ReviewStore

    init() {
        CredentialsImporter.runIfRequested()
        HeadlessRefresh.runIfRequested()
        SnapshotExporter.runIfRequested()

        let store = ReviewStore(islandPresenter: IslandWindowController.shared)
        _store = State(initialValue: store)
        Task { @MainActor in
            ReviewBarEdge.shared.start(store: store)
        }

        if DemoData.isDemoLaunch() && DemoData.isIslandDemoLaunch() {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(250))
                IslandWindowController.shared.present(
                    event: IslandEvent.demoApproved(),
                    iconImage: nil,
                    duration: IslandAutoDismissLogic.demoDuration
                )
            }
        }
    }

    var body: some Scene {
        MenuBarExtra {
            PopoverView(store: store)
        } label: {
            let summary = store.menuBarSummary
            HStack(spacing: 4) {
                Image(systemName: summary.symbolName)
                if let title = summary.title {
                    Text(title)
                }
            }
        }
        .menuBarExtraStyle(.window)

        Window("ReviewBar Settings", id: "settings") {
            SettingsView(store: store)
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)
    }
}
