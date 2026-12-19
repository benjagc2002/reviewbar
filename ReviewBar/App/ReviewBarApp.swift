import SwiftUI

@main
struct ReviewBarApp: App {
    @State private var store = ReviewStore(islandPresenter: IslandWindowController.shared)

    init() {
        CredentialsImporter.runIfRequested()
        SnapshotExporter.runIfRequested()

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
