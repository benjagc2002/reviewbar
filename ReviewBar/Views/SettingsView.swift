import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Bindable var store: ReviewStore

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @State private var issuerID: String = ""
    @State private var keyID: String = ""
    @State private var privateKeyPEM: String = ""
    @State private var selectedKeyFileName: String?
    @State private var hasSavedKeychainCredentials: Bool = false

    @State private var isTestingConnection: Bool = false
    @State private var statusBanner: StatusFeedback?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if store.isDemoMode {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .foregroundStyle(.secondary)
                    Text("Demo Mode is active. Network calls and Keychain access are disabled.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(Color.primary.opacity(0.05))

                Divider()
            }

            Form {
                Section {
                    TextField("Issuer ID", text: $issuerID, prompt: Text("00000000-0000-0000-0000-000000000000"))
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                        .disabled(store.isDemoMode)

                    TextField("Key ID", text: $keyID, prompt: Text("ABC123DEF4"))
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                        .disabled(store.isDemoMode)

                    LabeledContent("Private Key (.p8)") {
                        HStack(spacing: 8) {
                            if let selectedKeyFileName {
                                Label(selectedKeyFileName, systemImage: "doc.text")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            } else if !privateKeyPEM.isEmpty {
                                Label("Saved in Keychain", systemImage: "lock.fill")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.green)
                            } else {
                                Text("None selected")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.tertiary)
                            }

                            Button("Choose .p8…") {
                                pickPrivateKeyFile()
                            }
                            .disabled(store.isDemoMode)
                        }
                    }

                    if let statusBanner {
                        HStack(spacing: 6) {
                            Image(systemName: statusBanner.isError ? "xmark.circle.fill" : "checkmark.circle.fill")
                                .foregroundStyle(statusBanner.isError ? .red : .green)
                            Text(statusBanner.message)
                                .font(.system(size: 12))
                                .foregroundStyle(statusBanner.isError ? .red : .secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.top, 2)
                    }

                    HStack(spacing: 8) {
                        Button {
                            Task { await runConnectionTest() }
                        } label: {
                            if isTestingConnection {
                                HStack(spacing: 6) {
                                    ProgressView()
                                        .controlSize(.small)
                                    Text("Testing…")
                                }
                            } else {
                                Text("Test Connection")
                            }
                        }
                        .disabled(store.isDemoMode || isTestingConnection || !draftCredentials.isComplete)

                        Spacer()

                        if hasSavedKeychainCredentials {
                            Button("Remove", role: .destructive) {
                                removeSavedCredentials()
                            }
                            .disabled(store.isDemoMode)
                        }

                        Button("Save") {
                            saveDraftCredentials()
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(store.isDemoMode || !draftCredentials.isComplete)
                    }
                    .padding(.top, 4)
                } header: {
                    Text("App Store Connect API Key")
                } footer: {
                    Text("Stored exclusively in your macOS Keychain. ReviewBar never writes keys to UserDefaults or disk.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                Section {
                    Picker("Check Interval", selection: $store.pollInterval) {
                        ForEach(PollInterval.allCases) { interval in
                            Text(interval.label).tag(interval)
                        }
                    }
                    .pickerStyle(.segmented)

                    Toggle("Notify when app status changes", isOn: $store.notificationsEnabled)

                    Toggle("Show island on status change", isOn: $store.islandEnabled)

                    Toggle("Show edge tab on the right screen edge", isOn: $store.showEdgeTab)
                } header: {
                    Text("Polling & Notifications")
                } footer: {
                    Text("Also checks automatically when your Mac wakes from sleep.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                Section {
                    Picker("Panel Appearance", selection: $store.appearanceMode) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    Text(appearanceFooterText)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                } header: {
                    Text("Appearance")
                }
            }
            .formStyle(.grouped)
        }
        .frame(width: 470, height: store.isDemoMode ? 558 : 520)
        .onAppear {
            loadExistingCredentials()
        }
    }

    private var draftCredentials: Credentials {
        Credentials(issuerID: issuerID, keyID: keyID, privateKeyPEM: privateKeyPEM)
    }

    private var appearanceFooterText: String {
        if store.appearanceMode == .glass && reduceTransparency {
            return "Reduce Transparency is enabled in System Settings — falling back to Dark."
        }
        return store.appearanceMode.description
    }

    private func loadExistingCredentials() {
        guard !store.isDemoMode else { return }
        if let saved = store.loadSavedCredentials() {
            issuerID = saved.issuerID
            keyID = saved.keyID
            privateKeyPEM = saved.privateKeyPEM
            selectedKeyFileName = nil
            hasSavedKeychainCredentials = true
        } else {
            hasSavedKeychainCredentials = false
        }
    }

    private func pickPrivateKeyFile() {
        let panel = NSOpenPanel()
        panel.title = "Select App Store Connect .p8 Private Key"
        panel.prompt = "Choose"
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true

        if let p8Type = UTType(filenameExtension: "p8") {
            panel.allowedContentTypes = [p8Type, .data]
        }

        guard panel.runModal() == .OK, let url = panel.url else {
            return
        }

        do {
            let contents = try String(contentsOf: url, encoding: .utf8)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard contents.contains("BEGIN PRIVATE KEY") else {
                statusBanner = StatusFeedback(
                    message: "The selected file does not look like a PEM-encoded .p8 private key.",
                    isError: true
                )
                return
            }
            privateKeyPEM = contents
            selectedKeyFileName = url.lastPathComponent
            statusBanner = nil
        } catch {
            statusBanner = StatusFeedback(
                message: "Could not read file: \(error.localizedDescription)",
                isError: true
            )
        }
    }

    private func runConnectionTest() async {
        isTestingConnection = true
        statusBanner = nil
        defer { isTestingConnection = false }

        do {
            let appCount = try await store.testConnection(credentials: draftCredentials)
            let noun = appCount == 1 ? "app" : "apps"
            statusBanner = StatusFeedback(
                message: "Connected successfully — \(appCount) \(noun) accessible.",
                isError: false
            )
        } catch {
            statusBanner = StatusFeedback(
                message: error.localizedDescription,
                isError: true
            )
        }
    }

    private func saveDraftCredentials() {
        do {
            try store.saveCredentials(draftCredentials)
            hasSavedKeychainCredentials = true
            selectedKeyFileName = nil
            statusBanner = StatusFeedback(
                message: "Saved to Keychain and refreshing apps.",
                isError: false
            )
        } catch {
            statusBanner = StatusFeedback(
                message: error.localizedDescription,
                isError: true
            )
        }
    }

    private func removeSavedCredentials() {
        do {
            try store.clearCredentials()
            issuerID = ""
            keyID = ""
            privateKeyPEM = ""
            selectedKeyFileName = nil
            hasSavedKeychainCredentials = false
            statusBanner = StatusFeedback(
                message: "Credentials removed from Keychain.",
                isError: false
            )
        } catch {
            statusBanner = StatusFeedback(
                message: error.localizedDescription,
                isError: true
            )
        }
    }
}

private struct StatusFeedback {
    let message: String
    let isError: Bool
}
