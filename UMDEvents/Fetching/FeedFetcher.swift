import Foundation

struct FetchResult: Sendable {
    var items: [FetchedItem] = []
    var succeededSourceIDs: Set<String> = []
    /// Source name -> error description.
    var failures: [String: String] = [:]
}

struct FeedFetcher: Sendable {
    static let userAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X) UMDEvents/1.0"

    static func download(_ url: URL, limit: Int? = nil) async throws -> Data {
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        guard let limit else {
            let (data, response) = try await URLSession.shared.data(for: request)
            try check(response)
            return data
        }
        let (bytes, response) = try await URLSession.shared.bytes(for: request)
        // Stops the rest of the download.
        defer { bytes.task.cancel() }
        try check(response)
        var data = Data(capacity: limit)
        for try await byte in bytes {
            data.append(byte)
            if data.count >= limit { break }
        }
        return data
    }

    private static func check(_ response: URLResponse) throws {
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw FeedError.badStatus(http.statusCode)
        }
    }

    func fetch(_ source: FeedSource, trackedIDs: Set<String> = []) async throws -> [FetchedItem] {
        let data = try await Self.download(source.url, limit: source.byteLimit)
        let items = try parse(data, source: source, trackedIDs: trackedIDs)
        return CampusFeeds.adjust(items, sourceID: source.id, trackedIDs: trackedIDs)
    }

    private func parse(_ data: Data, source: FeedSource, trackedIDs: Set<String>) throws -> [FetchedItem] {
        switch source.kind {
        case .rss:
            // Alerts have no other text field, and safety instructions shouldn't be cut off.
            return try RSSParser.parse(data, sourceID: source.id,
                                       maxSummaryLength: source.id == CampusFeeds.alertsID
                                           ? RSSParser.maxContentLength : RSSParser.maxSummaryLength)
        case .ical:
            return ICalParser.parse(String(decoding: data, as: UTF8.self), sourceID: source.id, trackedIDs: trackedIDs)
        case .htmlList(let rule):
            return HTMLListScraper.parse(String(decoding: data, as: UTF8.self), baseURL: source.url,
                                         rule: rule, sourceID: source.id)
        }
    }

    func fetchAll(_ sources: [FeedSource], trackedIDs: Set<String> = []) async -> FetchResult {
        await withTaskGroup(of: (FeedSource, Result<[FetchedItem], Error>).self) { group in
            for source in sources {
                group.addTask {
                    do { return (source, .success(try await fetch(source, trackedIDs: trackedIDs))) }
                    catch { return (source, .failure(error)) }
                }
            }
            var result = FetchResult()
            for await (source, outcome) in group {
                switch outcome {
                case .success(let items):
                    result.items += items
                    result.succeededSourceIDs.insert(source.id)
                case .failure(let error):
                    result.failures[source.name] = error.localizedDescription
                }
            }
            return result
        }
    }
}
