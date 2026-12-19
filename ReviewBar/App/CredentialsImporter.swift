import Foundation

/// Headless setup: `ReviewBar -importCredentials <file.json>` reads
/// `{"issuerID": "...", "keyID": "...", "privateKeyPEM": "..."}`, stores it in
/// the Keychain (owned by this app, so no access prompt later), deletes the
/// file and exits. Useful for scripted installs.
enum CredentialsImporter {
    static func runIfRequested(arguments: [String] = CommandLine.arguments) {
        guard let index = arguments.firstIndex(of: "-importCredentials"),
              index + 1 < arguments.count else { return }
        let url = URL(fileURLWithPath: arguments[index + 1])
        do {
            let data = try Data(contentsOf: url)
            let credentials = try JSONDecoder().decode(Credentials.self, from: data)
            guard credentials.isComplete else {
                FileHandle.standardError.write(Data("Incomplete credentials.\n".utf8))
                exit(1)
            }
            try KeychainStore().save(credentials)
            try? FileManager.default.removeItem(at: url)
            print("Saved credentials for key \(credentials.maskedKeyID).")
            exit(0)
        } catch {
            FileHandle.standardError.write(Data("Import failed: \(error.localizedDescription)\n".utf8))
            exit(1)
        }
    }
}
