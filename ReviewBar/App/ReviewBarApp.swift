import SwiftUI

@main
struct ReviewBarApp: App {
    @State private var store = ReviewStore()

    init() {
        CredentialsImporter.runIfRequested()
        SnapshotExporter.runIfRequested()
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
