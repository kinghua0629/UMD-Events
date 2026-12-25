import Foundation

/// Select a publisher-supplied image before the HTML is converted to plain text.
enum FeedImage {
    private static let imageTag = HTMLText.regex(#"<img\b[^>]*>"#)
    private static let extensions: Set<String> = ["jpg", "jpeg", "png", "webp", "gif", "avif", "heic"]

    static func resolve(_ value: String?, base: URL? = nil) -> URL? {
        guard let value else { return nil }
        let path = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !path.isEmpty, !path.hasPrefix("#"),
              let url = URL(string: path.hasPrefix("//") ? "https:" + path : path, relativeTo: base)?.absoluteURL,
              url.scheme?.lowercased() == "https", url.host != nil, url.user == nil, url.password == nil,
              !["svg", "ico", "pdf"].contains(url.pathExtension.lowercased()),
              !["pixel", "spacer", "blank", "1x1", "favicon"].contains(url.deletingPathExtension().lastPathComponent.lowercased())
        else { return nil }
        return url
    }

    static func isImage(_ path: String, mime: String?) -> Bool {
        if let mime, !mime.isEmpty { return mime.lowercased().hasPrefix("image/") }
        guard let url = URL(string: path) else { return false }
        return extensions.contains(url.pathExtension.lowercased())
    }

    static func inline(in html: String, base: URL?) -> URL? {
        for match in HTMLText.matches(imageTag, in: html) {
            guard let tag = HTMLText.group(match, 0, in: html) else { continue }
            let dimensions = ["width", "height"].compactMap { HTMLText.attribute($0, in: tag).flatMap(Int.init) }
            if dimensions.contains(where: { $0 < 32 }) { continue }
            for key in ["data-src", "data-lazy-src", "src"] {
                if let url = resolve(HTMLText.attribute(key, in: tag), base: base) { return url }
            }
        }
        return nil
    }

    static func page(in html: String, body: String, base: URL?) -> URL? {
        for key in ["og:image:secure_url", "og:image", "twitter:image", "twitter:image:src"] {
            if let url = resolve(HTMLText.metaContent(key, in: html), base: base) { return url }
        }
        return inline(in: body, base: base)
    }

    /// TerpLink's calendar is authoritative for dates. Match companion RSS art only by event URL.
    static func addingPosters(to events: [FetchedItem], from stories: [FetchedItem]) -> [FetchedItem] {
        func key(_ item: FetchedItem) -> String? {
            guard let url = item.link ?? URL(string: item.guid),
                  url.host?.lowercased() == "terplink.umd.edu", url.path.hasPrefix("/event/"),
                  !url.lastPathComponent.isEmpty, url.lastPathComponent.allSatisfy(\.isNumber) else { return nil }
            return url.lastPathComponent
        }
        var posters: [String: URL] = [:]
        for story in stories {
            if let id = key(story), let image = story.imageURL { posters[id] = image }
        }
        return events.map { event in
            guard event.imageURL == nil, let id = key(event), let poster = posters[id] else { return event }
            var copy = event
            copy.imageURL = poster
            return copy
        }
    }
}
