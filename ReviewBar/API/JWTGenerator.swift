import CryptoKit
import Foundation

enum JWTError: LocalizedError, Equatable, Sendable {
    case invalidCredentials
    case invalidPrivateKey(String)
    case encodingFailed
    case signingFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidCredentials:
            return "Issuer ID, Key ID, and private key are all required."
        case .invalidPrivateKey(let detail):
            return "Invalid .p8 private key: \(detail)"
        case .encodingFailed:
            return "Could not encode JWT header or claims."
        case .signingFailed(let detail):
            return "Could not sign JWT token: \(detail)"
        }
    }
}

struct JWTHeader: Codable, Equatable, Sendable {
    let alg: String
    let kid: String
    let typ: String

    init(keyID: String) {
        self.alg = "ES256"
        self.kid = keyID
        self.typ = "JWT"
    }
}

struct JWTClaims: Codable, Equatable, Sendable {
    let iss: String
    let iat: Int
    let exp: Int
    let aud: String

    init(issuerID: String, issuedAt: Date, lifetime: TimeInterval = 1200) {
        let iatSeconds = Int(issuedAt.timeIntervalSince1970.rounded(.down))
        self.iss = issuerID
        self.iat = iatSeconds
        self.exp = iatSeconds + Int(lifetime)
        self.aud = "appstoreconnect-v1"
    }
}

enum JWTGenerator {
    static let defaultLifetime: TimeInterval = 20 * 60

    static func generate(
        credentials: Credentials,
        now: Date = Date(),
        lifetime: TimeInterval = defaultLifetime
    ) throws -> String {
        guard credentials.isComplete else {
            throw JWTError.invalidCredentials
        }

        let privateKey: P256.Signing.PrivateKey
        do {
            privateKey = try P256.Signing.PrivateKey(pemRepresentation: credentials.privateKeyPEM)
        } catch {
            throw JWTError.invalidPrivateKey(error.localizedDescription)
        }

        let header = JWTHeader(keyID: credentials.keyID)
        let claims = JWTClaims(issuerID: credentials.issuerID, issuedAt: now, lifetime: lifetime)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]

        let headerData: Data
        let claimsData: Data
        do {
            headerData = try encoder.encode(header)
            claimsData = try encoder.encode(claims)
        } catch {
            throw JWTError.encodingFailed
        }

        let signingInput = "\(base64URLEncode(headerData)).\(base64URLEncode(claimsData))"

        let signature: P256.Signing.ECDSASignature
        do {
            signature = try privateKey.signature(for: Data(signingInput.utf8))
        } catch {
            throw JWTError.signingFailed(error.localizedDescription)
        }

        let encodedSignature = base64URLEncode(signature.rawRepresentation)
        return "\(signingInput).\(encodedSignature)"
    }

    static func base64URLEncode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    static func base64URLDecode(_ string: String) -> Data? {
        var base64 = string
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = base64.count % 4
        if remainder > 0 {
            base64 += String(repeating: "=", count: 4 - remainder)
        }
        return Data(base64Encoded: base64)
    }
}
