import Foundation

enum AppStoreConnectError: LocalizedError, Sendable {
    case unauthorized
    case forbidden
    case rateLimited
    case httpError(statusCode: Int, detail: String?)
    case invalidURL
    case invalidResponse
    case networkError(String)

    var errorDescription: String? {
        switch self {
        case .unauthorized:
            return "Authentication failed (401). Check your Issuer ID, Key ID, and .p8 key."
        case .forbidden:
            return "Access denied (403). Your API key needs the App Manager or Developer role."
        case .rateLimited:
            return "Rate limited by App Store Connect. Try again shortly."
        case .httpError(let code, let detail):
            if let detail, !detail.isEmpty {
                return "App Store Connect error (\(code)): \(detail)"
            }
            return "App Store Connect returned HTTP \(code)."
        case .invalidURL:
            return "Could not build App Store Connect request URL."
        case .invalidResponse:
            return "Received an unexpected response from App Store Connect."
        case .networkError(let message):
            return "Network error: \(message)"
        }
    }
}

struct AppStoreConnectClient: Sendable {
    private let session: URLSession
    private let baseURL: URL

    init(
        session: URLSession = .shared,
        baseURL: URL = URL(string: "https://api.appstoreconnect.apple.com")!
    ) {
        self.session = session
        self.baseURL = baseURL
    }

    /// Tests credentials against `/v1/apps?limit=1` and returns the total app count if available.
    func testConnection(credentials: Credentials) async throws -> Int {
        let token = try JWTGenerator.generate(credentials: credentials)
        var components = URLComponents(url: baseURL.appendingPathComponent("v1/apps"), resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "limit", value: "1"),
            URLQueryItem(name: "fields[apps]", value: "name,bundleId")
        ]
        guard let url = components?.url else {
            throw AppStoreConnectError.invalidURL
        }

        let response: AppsResponse = try await performRequest(url: url, token: token)
        return response.meta?.paging?.total ?? response.data.count
    }

    /// Fetches all apps (paginated) and resolves the most relevant App Store version for each app.
    func fetchAppReviews(credentials: Credentials) async throws -> [AppReviewItem] {
        let token = try JWTGenerator.generate(credentials: credentials)
        let apps = try await fetchAllApps(token: token)

        guard !apps.isEmpty else {
            return []
        }

        let maxConcurrentRequests = 6
        var items: [AppReviewItem] = []
        items.reserveCapacity(apps.count)

        try await withThrowingTaskGroup(of: AppReviewItem?.self) { group in
            var iterator = apps.makeIterator()

            for _ in 0..<min(maxConcurrentRequests, apps.count) {
                if let app = iterator.next() {
                    group.addTask {
                        try await fetchMostRelevantItem(for: app, token: token)
                    }
                }
            }

            while let result = try await group.next() {
                if let item = result {
                    items.append(item)
                }
                if let nextApp = iterator.next() {
                    group.addTask {
                        try await fetchMostRelevantItem(for: nextApp, token: token)
                    }
                }
            }
        }

        return AppReviewSorter.sort(items)
    }

    private func fetchAllApps(token: String) async throws -> [ASCAppResource] {
        var components = URLComponents(url: baseURL.appendingPathComponent("v1/apps"), resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "limit", value: "200"),
            URLQueryItem(name: "fields[apps]", value: "name,bundleId")
        ]
        guard var nextURL = components?.url else {
            throw AppStoreConnectError.invalidURL
        }

        var allApps: [ASCAppResource] = []
        var pagesFetched = 0
        let maxPages = 50

        while pagesFetched < maxPages {
            let page: AppsResponse = try await performRequest(url: nextURL, token: token)
            allApps.append(contentsOf: page.data)
            pagesFetched += 1

            guard let nextLink = page.links?.next, let url = URL(string: nextLink) else {
                break
            }
            nextURL = url
        }

        return allApps
    }

    private func fetchMostRelevantItem(
        for app: ASCAppResource,
        token: String
    ) async throws -> AppReviewItem? {
        var components = URLComponents(
            url: baseURL.appendingPathComponent("v1/apps/\(app.id)/appStoreVersions"),
            resolvingAgainstBaseURL: false
        )
        components?.queryItems = [
            URLQueryItem(name: "limit", value: "5"),
            URLQueryItem(
                name: "fields[appStoreVersions]",
                value: "appStoreState,versionString,createdDate,releaseType,platform"
            )
        ]
        guard let url = components?.url else {
            throw AppStoreConnectError.invalidURL
        }

        let response: AppStoreVersionsResponse = try await performRequest(url: url, token: token)
        let snapshots = response.data.compactMap { resource -> AppStoreVersionSnapshot? in
            let rawState = resource.attributes.appStoreState ?? resource.attributes.appVersionState
            guard let rawState else { return nil }

            return AppStoreVersionSnapshot(
                id: resource.id,
                versionString: resource.attributes.versionString ?? "—",
                rawState: rawState,
                createdDate: Self.parseISO8601Date(resource.attributes.createdDate),
                stateChangeDate: nil,
                releaseType: resource.attributes.releaseType,
                platform: resource.attributes.platform
            )
        }

        guard let selected = VersionSelector.selectMostRelevant(from: snapshots),
              let status = selected.status
        else {
            return nil
        }

        let hasLiveVersion = snapshots.contains(where: \.isLive)
        return AppReviewItem(
            id: app.id,
            name: app.attributes.name ?? app.attributes.bundleId ?? "Unnamed App",
            bundleID: app.attributes.bundleId ?? "",
            versionString: selected.versionString,
            rawState: selected.rawState,
            status: status,
            platform: selected.platform,
            releaseType: selected.releaseType,
            statusSinceDate: selected.effectiveSinceDate,
            hasLiveVersion: hasLiveVersion,
            iconURL: nil
        )
    }

    private func performRequest<T: Decodable>(url: URL, token: String) async throws -> T {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 20

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw AppStoreConnectError.networkError(error.localizedDescription)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw AppStoreConnectError.invalidResponse
        }

        switch httpResponse.statusCode {
        case 200...299:
            do {
                return try JSONDecoder().decode(T.self, from: data)
            } catch {
                throw AppStoreConnectError.invalidResponse
            }
        case 401:
            throw AppStoreConnectError.unauthorized
        case 403:
            throw AppStoreConnectError.forbidden
        case 429:
            throw AppStoreConnectError.rateLimited
        default:
            let apiError = try? JSONDecoder().decode(ASCErrorResponse.self, from: data)
            let detail = apiError?.errors.first?.detail ?? apiError?.errors.first?.title
            throw AppStoreConnectError.httpError(statusCode: httpResponse.statusCode, detail: detail)
        }
    }

    private static func parseISO8601Date(_ value: String?) -> Date? {
        guard let value, !value.isEmpty else { return nil }
        let withFractional = ISO8601DateFormatter()
        withFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let parsed = withFractional.date(from: value) {
            return parsed
        }
        let standard = ISO8601DateFormatter()
        standard.formatOptions = [.withInternetDateTime]
        return standard.date(from: value)
    }
}

// MARK: - App Store Connect JSON DTOs

private struct AppsResponse: Decodable {
    let data: [ASCAppResource]
    let links: ASCPagedLinks?
    let meta: ASCMeta?
}

private struct ASCAppResource: Decodable {
    let id: String
    let attributes: Attributes

    struct Attributes: Decodable {
        let name: String?
        let bundleId: String?
    }
}

private struct ASCPagedLinks: Decodable {
    let next: String?
}

private struct ASCMeta: Decodable {
    let paging: Paging?

    struct Paging: Decodable {
        let total: Int?
    }
}

private struct AppStoreVersionsResponse: Decodable {
    let data: [ASCVersionResource]
}

private struct ASCVersionResource: Decodable {
    let id: String
    let attributes: Attributes

    struct Attributes: Decodable {
        let appStoreState: String?
        let appVersionState: String?
        let versionString: String?
        let createdDate: String?
        let releaseType: String?
        let platform: String?
    }
}

private struct ASCErrorResponse: Decodable {
    let errors: [ASCErrorDetail]

    struct ASCErrorDetail: Decodable {
        let title: String?
        let detail: String?
    }
}
