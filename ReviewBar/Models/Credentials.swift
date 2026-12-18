import Foundation

struct Credentials: Codable, Equatable, Sendable {
    let issuerID: String
    let keyID: String
    let privateKeyPEM: String

    init(issuerID: String, keyID: String, privateKeyPEM: String) {
        self.issuerID = issuerID.trimmingCharacters(in: .whitespacesAndNewlines)
        self.keyID = keyID.trimmingCharacters(in: .whitespacesAndNewlines)
        self.privateKeyPEM = privateKeyPEM.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var isComplete: Bool {
        !issuerID.isEmpty && !keyID.isEmpty && !privateKeyPEM.isEmpty
    }

    var maskedKeyID: String {
        guard keyID.count > 4 else { return "••••" }
        return "\(keyID.prefix(2))••••\(keyID.suffix(2))"
    }
}
