import CryptoKit
import XCTest
@testable import ReviewBar

final class JWTGeneratorTests: XCTestCase {
    func testGeneratesValidES256JWTWithExpectedHeaderAndClaims() throws {
        let key = P256.Signing.PrivateKey()
        let credentials = Credentials(
            issuerID: "11111111-2222-3333-4444-555555555555",
            keyID: "TESTKEY123",
            privateKeyPEM: key.pemRepresentation
        )
        let fixedNow = Date(timeIntervalSince1970: 1_750_000_000)

        let token = try JWTGenerator.generate(credentials: credentials, now: fixedNow)
        let segments = token.split(separator: ".").map(String.init)
        XCTAssertEqual(segments.count, 3, "JWT must have header, payload, and signature segments")

        // Base64URL must not contain standard Base64 padding or URL-unsafe chars.
        for segment in segments {
            XCTAssertFalse(segment.contains("+"))
            XCTAssertFalse(segment.contains("/"))
            XCTAssertFalse(segment.contains("="))
        }

        let headerData = try XCTUnwrap(JWTGenerator.base64URLDecode(segments[0]))
        let header = try JSONDecoder().decode(JWTHeader.self, from: headerData)
        XCTAssertEqual(header.alg, "ES256")
        XCTAssertEqual(header.kid, "TESTKEY123")
        XCTAssertEqual(header.typ, "JWT")

        let claimsData = try XCTUnwrap(JWTGenerator.base64URLDecode(segments[1]))
        let claims = try JSONDecoder().decode(JWTClaims.self, from: claimsData)
        XCTAssertEqual(claims.iss, "11111111-2222-3333-4444-555555555555")
        XCTAssertEqual(claims.aud, "appstoreconnect-v1")
        XCTAssertEqual(claims.iat, 1_750_000_000)
        XCTAssertEqual(claims.exp, 1_750_001_200, "Expiry must be 20 minutes (1200s) after iat")

        // Verify cryptographic ES256 signature with the corresponding public key.
        let signatureData = try XCTUnwrap(JWTGenerator.base64URLDecode(segments[2]))
        let signature = try P256.Signing.ECDSASignature(rawRepresentation: signatureData)
        let signingInput = Data("\(segments[0]).\(segments[1])".utf8)
        XCTAssertTrue(key.publicKey.isValidSignature(signature, for: signingInput))
    }

    func testRejectsIncompleteCredentials() {
        let incomplete = Credentials(issuerID: "", keyID: "KEY123", privateKeyPEM: "pem")
        XCTAssertThrowsError(try JWTGenerator.generate(credentials: incomplete)) { error in
            XCTAssertEqual(error as? JWTError, .invalidCredentials)
        }
    }

    func testRejectsMalformedPrivateKey() {
        let invalid = Credentials(
            issuerID: "11111111-2222-3333-4444-555555555555",
            keyID: "KEY123",
            privateKeyPEM: "not-a-valid-pem"
        )
        XCTAssertThrowsError(try JWTGenerator.generate(credentials: invalid)) { error in
            if case .invalidPrivateKey = error as? JWTError {
                // Expected
            } else {
                XCTFail("Expected invalidPrivateKey error, got \(error)")
            }
        }
    }
}
