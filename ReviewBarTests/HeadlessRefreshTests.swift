import CryptoKit
import XCTest
@testable import ReviewBar

private struct StubKeychain: CredentialsStoring {
    var credentials: Credentials?
    func save(_ credentials: Credentials) throws {}
    func load() throws -> Credentials? { credentials }
    func delete() throws {}
}

private struct SilentNotifier: StatusNotifying {
    func requestAuthorization() async -> Bool { false }
    func notify(events: [StatusChangeEvent]) async {}
}

private final class StubURLProtocol: URLProtocol {
    nonisolated(unsafe) static var status = 200

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let response = HTTPURLResponse(url: request.url!, statusCode: Self.status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(#"{ "data": [] }"#.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

@MainActor
final class HeadlessRefreshTests: XCTestCase {
    private var statusURL: URL!

    override func setUp() async throws {
        statusURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("headless-\(UUID().uuidString)/status.json")
        StubURLProtocol.status = 200
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: statusURL.deletingLastPathComponent())
    }

    private func makeStore(credentials: Credentials?) -> ReviewStore {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        return ReviewStore(
            keychain: StubKeychain(credentials: credentials),
            client: AppStoreConnectClient(session: URLSession(configuration: config)),
            statePersistence: StatePersistence(suiteName: "reviewbar.headless.\(UUID().uuidString)"),
            notifier: SilentNotifier(),
            companionExport: CompanionExport(fileURL: statusURL),
            defaults: UserDefaults(suiteName: "reviewbar.headless.\(UUID().uuidString)")!,
            isDemoMode: false,
            startBackgroundWork: false
        )
    }

    private var validCredentials: Credentials {
        Credentials(issuerID: "11111111-2222-3333-4444-555555555555", keyID: "TESTKEY123",
                    privateKeyPEM: P256.Signing.PrivateKey().pemRepresentation)
    }

    func testRequestedOnlyWithFlag() {
        XCTAssertTrue(HeadlessRefresh.isRequested(arguments: ["ReviewBar", "-refreshStatus"]))
        XCTAssertFalse(HeadlessRefresh.isRequested(arguments: ["ReviewBar", "-demo", "YES"]))
    }

    func testSuccessWritesStatusFileAndExitsZero() async throws {
        let code = await HeadlessRefresh.run(store: makeStore(credentials: validCredentials))
        XCTAssertEqual(code, 0)
        XCTAssertTrue(FileManager.default.fileExists(atPath: statusURL.path))
    }

    func testFetchFailureExitsOneAndWritesNothing() async {
        StubURLProtocol.status = 500
        let code = await HeadlessRefresh.run(store: makeStore(credentials: validCredentials))
        XCTAssertEqual(code, 1)
        XCTAssertFalse(FileManager.default.fileExists(atPath: statusURL.path))
    }

    func testNoCredentialsExitsOne() async {
        let code = await HeadlessRefresh.run(store: makeStore(credentials: nil))
        XCTAssertEqual(code, 1)
        XCTAssertFalse(FileManager.default.fileExists(atPath: statusURL.path))
    }
}
