import Foundation

enum FeedError: LocalizedError {
    case badStatus(Int)
    case unparseable

    var errorDescription: String? {
        switch self {
        case .badStatus(let code): "HTTP \(code)"
        case .unparseable: "Feed could not be parsed"
        }
    }

    /// True for failures that say nothing about the page itself, so the download is worth repeating.
    static func isTemporary(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        if case FeedError.badStatus(let code) = error { return code == 408 || code == 429 || code >= 500 }
        switch (error as? URLError)?.code {
        case .cancelled, .timedOut, .networkConnectionLost, .notConnectedToInternet, .dnsLookupFailed,
             .cannotConnectToHost, .dataNotAllowed, .internationalRoamingOff, .callIsActive: return true
        default: return false
        }
    }
}

/// Parses RSS 2.0 and Atom feeds.
final class RSSParser: NSObject, XMLParserDelegate {
    static let maxSummaryLength = 1_000
    static let maxContentLength = 8_000

    static func parse(_ data: Data, sourceID: String, maxSummaryLength: Int = maxSummaryLength) throws -> [FetchedItem] {
        let delegate = RSSParser(sourceID: sourceID, summaryLimit: maxSummaryLength)
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        let ok = parser.parse()
        if !ok && delegate.items.isEmpty {
            throw parser.parserError ?? FeedError.unparseable
        }
        return delegate.items
    }

    private let sourceID: String
    private let summaryLimit: Int
    private(set) var items: [FetchedItem] = []
    private var fields: [String: String]?
    private var media: [String] = []
    private var thumbnails: [String] = []
    private var atomLink: String?
    private var text = ""

    private init(sourceID: String, summaryLimit: Int) {
        self.sourceID = sourceID
        self.summaryLimit = summaryLimit
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        if elementName == "item" || elementName == "entry" {
            fields = [:]
            atomLink = nil
            media = []
            thumbnails = []
        } else if fields != nil, elementName == "link", let href = attributeDict["href"] {
            let rel = attributeDict["rel"] ?? "alternate"
            if rel == "alternate", atomLink == nil { atomLink = href }
            if rel == "enclosure", FeedImage.isImage(href, mime: attributeDict["type"]) { media.append(href) }
        } else if fields != nil, let path = attributeDict["url"] {
            if elementName == "media:thumbnail" {
                thumbnails.append(path)
            } else if ["media:content", "enclosure"].contains(elementName),
                      attributeDict["medium"] == "image" || FeedImage.isImage(path, mime: attributeDict["type"]) {
                media.append(path)
            }
        } else if fields != nil, elementName == "img", let src = attributeDict["src"] {
            thumbnails.append(src)
        }
        text = ""
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        text += string
    }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        text += String(decoding: CDATABlock, as: UTF8.self)
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?) {
        guard var current = fields else { return }
        if elementName == "item" || elementName == "entry" {
            if let item = makeItem(current) { items.append(item) }
            fields = nil
            return
        }
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !value.isEmpty, current[elementName] == nil {
            current[elementName] = value
            fields = current
        }
        text = ""
    }

    private func makeItem(_ f: [String: String]) -> FetchedItem? {
        let title = HTMLText.plain(f["title"] ?? "")
        let linkString = f["link"] ?? atomLink
        let link = linkString.flatMap { URL(string: $0.trimmingCharacters(in: .whitespacesAndNewlines)) }
        guard !title.isEmpty || link != nil else { return nil }

        let summaryHTML = f["description"] ?? f["summary"] ?? ""
        let contentHTML = f["content:encoded"] ?? f["content"]
        var summary = HTMLText.plain(summaryHTML)
        let content = contentHTML.map { String(HTMLText.plain($0).prefix(Self.maxContentLength)) }
        if summary.isEmpty, let content { summary = content }

        let image = media.lazy.compactMap { FeedImage.resolve($0, base: link) }.first
            ?? FeedImage.inline(in: contentHTML ?? "", base: link)
            ?? FeedImage.inline(in: summaryHTML, base: link)
            ?? thumbnails.lazy.compactMap { FeedImage.resolve($0, base: link) }.first
        let guid = f["guid"] ?? f["id"] ?? linkString ?? title
        return FetchedItem(
            sourceID: sourceID,
            guid: guid,
            title: title.isEmpty ? (linkString ?? "") : title,
            link: link,
            published: DateParsing.parse(f["pubDate"] ?? f["published"] ?? f["updated"] ?? f["dc:date"]),
            summary: String(summary.prefix(summaryLimit)),
            content: content,
            imageURL: image
        )
    }
}
