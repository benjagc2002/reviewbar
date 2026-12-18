import Foundation

actor IconFetcher {
    private let session: URLSession
    private var artworkURLCache: [String: URL?] = [:]
    private var imageDataCache: [URL: Data] = [:]

    init(session: URLSession = .shared) {
        self.session = session
    }

    /// Looks up the app's artwork URL via iTunes Lookup API and caches the result per bundle ID.
    func artworkURL(forBundleID bundleID: String) async -> URL? {
        guard !bundleID.isEmpty else { return nil }

        if let cached = artworkURLCache[bundleID] {
            return cached
        }

        var components = URLComponents(string: "https://itunes.apple.com/lookup")
        components?.queryItems = [URLQueryItem(name: "bundleId", value: bundleID)]
        guard let url = components?.url else {
            return nil
        }

        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 10
            let (data, response) = try await session.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse,
                  (200...299).contains(httpResponse.statusCode)
            else {
                return nil
            }

            let decoded = try JSONDecoder().decode(ITunesLookupResponse.self, from: data)
            let urlString = decoded.results.first?.artworkUrl100
                ?? decoded.results.first?.artworkUrl60
                ?? decoded.results.first?.artworkUrl512
            let resolved = urlString.flatMap(URL.init(string:))
            artworkURLCache[bundleID] = resolved
            return resolved
        } catch {
            return nil
        }
    }

    func imageData(for url: URL) async -> Data? {
        if let cached = imageDataCache[url] {
            return cached
        }

        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 10
            let (data, response) = try await session.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse,
                  (200...299).contains(httpResponse.statusCode),
                  !data.isEmpty
            else {
                return nil
            }
            imageDataCache[url] = data
            return data
        } catch {
            return nil
        }
    }
}

private struct ITunesLookupResponse: Decodable {
    let results: [ResultItem]

    struct ResultItem: Decodable {
        let artworkUrl60: String?
        let artworkUrl100: String?
        let artworkUrl512: String?
    }
}
