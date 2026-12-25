import Foundation

/// Minimal iCalendar (RFC 5545) VEVENT parser.
enum ICalParser {
    static let defaultTimeZone = TimeZone(identifier: "America/New_York") ?? .current

    /// Returns events that haven't ended and start between 12 h ago and `horizon` from `now`,
    /// sorted by start. Long-running "events" that began earlier (e.g. semester-long club
    /// operations) are dropped so they don't crowd the list.
    static func parse(_ text: String, sourceID: String, now: Date = .now,
                      horizon: TimeInterval = EventPlanning.horizon, limit: Int = 600, trackedIDs: Set<String> = []) -> [FetchedItem] {
        var events: [FetchedItem] = []
        var updates: [FetchedItem] = []
        var categories: [String] = []
        var props: [String: (value: String, params: [String: String])]?

        for line in unfold(text) {
            if line == "BEGIN:VEVENT" {
                props = [:]
                categories = []
            } else if line == "END:VEVENT" {
                if let p = props {
                    if p["STATUS"]?.value.uppercased() == "CANCELLED" {
                        // A cancellation may only contain the UID. Never treat a missing listing as cancelled.
                        if let uid = p["UID"]?.value ?? p["URL"]?.value {
                            let item = FetchedItem(sourceID: sourceID, guid: unescape(uid), title: "", summary: "",
                                                   isCancelled: true)
                            if trackedIDs.contains(item.articleID) { updates.append(item) }
                        }
                    } else if let item = makeItem(p, sourceID: sourceID, categories: categories) {
                        events.append(item)
                    }
                }
                props = nil
            } else if props != nil, let (name, params, value) = splitProperty(line) {
                if name == "CATEGORIES" {
                    categories += value.components(separatedBy: ",")
                } else if props?[name] == nil {
                    props?[name] = (value, params)
                }
            }
        }

        // An all-day event starts at midnight, so today's can be up to a day old.
        func earliestStart(_ item: FetchedItem) -> Date { now.addingTimeInterval(item.isAllDay ? -25 * 3600 : -12 * 3600) }
        let end = now.addingTimeInterval(horizon)
        let visible = events
            .filter { item in
                guard let start = item.eventStart else { return false }
                return EventPlanning.end(start: start, end: item.eventEnd) > now && start >= earliestStart(item) && start <= end
            }
            .sorted { ($0.eventStart ?? .distantFuture) < ($1.eventStart ?? .distantFuture) }
            .prefix(limit)
        // Keep the discovery window bounded, but reconcile known events moved outside it.
        let included = Set(visible.map(\.articleID))
        updates += events.filter { trackedIDs.contains($0.articleID) && !included.contains($0.articleID) }
        return Array(visible) + updates
    }

    /// Joins folded lines (continuation lines start with a space or tab).
    static func unfold(_ text: String) -> [String] {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        var lines: [String] = []
        for raw in normalized.split(separator: "\n", omittingEmptySubsequences: false) {
            if (raw.hasPrefix(" ") || raw.hasPrefix("\t")), !lines.isEmpty {
                lines[lines.count - 1] += raw.dropFirst()
            } else {
                lines.append(String(raw))
            }
        }
        return lines
    }

    private static func splitProperty(_ line: String) -> (String, [String: String], String)? {
        guard let colon = line.firstIndex(of: ":") else { return nil }
        let head = line[..<colon]
        let value = String(line[line.index(after: colon)...])
        let parts = head.split(separator: ";")
        guard let first = parts.first else { return nil }
        var params: [String: String] = [:]
        for part in parts.dropFirst() {
            let kv = part.split(separator: "=", maxSplits: 1)
            if kv.count == 2 {
                params[kv[0].uppercased()] = kv[1].trimmingCharacters(in: CharacterSet(charactersIn: "\""))
            }
        }
        return (first.uppercased(), params, value)
    }

    static func unescape(_ s: String) -> String {
        var out = ""
        var iterator = s.makeIterator()
        while let c = iterator.next() {
            guard c == "\\", let next = iterator.next() else { out.append(c); continue }
            switch next {
            case "n", "N": out.append("\n")
            default: out.append(next)
            }
        }
        return out
    }

    static func parseDate(_ value: String, params: [String: String]) -> Date? {
        let v = value.trimmingCharacters(in: .whitespaces)
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        let tz = params["TZID"].flatMap(TimeZone.init(identifier:)) ?? defaultTimeZone
        if v.hasSuffix("Z") {
            f.timeZone = TimeZone(identifier: "UTC")
            f.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        } else if v.count == 8 {
            f.timeZone = tz
            f.dateFormat = "yyyyMMdd"
        } else {
            f.timeZone = tz
            f.dateFormat = "yyyyMMdd'T'HHmmss"
        }
        return f.date(from: v)
    }

    private static func makeItem(_ p: [String: (value: String, params: [String: String])], sourceID: String, categories: [String]) -> FetchedItem? {
        guard let summary = p["SUMMARY"].map({ unescape($0.value) }), !summary.isEmpty,
              let startProp = p["DTSTART"], let start = parseDate(startProp.value, params: startProp.params)
        else { return nil }

        let isAllDay = startProp.value.trimmingCharacters(in: .whitespaces).count == 8
        let end = p["DTEND"].flatMap { parseDate($0.value, params: $0.params) }
            ?? (isAllDay ? start.addingTimeInterval(86_400) : nil)
        let urlString = p["URL"].map { unescape($0.value) }
        let uid = p["UID"].map { unescape($0.value) }

        var description = p["DESCRIPTION"].map { unescape($0.value) } ?? ""
        if let range = description.range(of: "Additional Information can be found at:") {
            description = String(description[..<range.lowerBound])
        }
        // Some calendars HTML-escape the "&" in links.
        let link = urlString.flatMap { URL(string: HTMLText.decodeEntities($0)) }
        let attachment = p["ATTACH"].flatMap { property -> URL? in
            guard property.params["ENCODING"] == nil,
                  FeedImage.isImage(property.value, mime: property.params["FMTTYPE"]) else { return nil }
            return FeedImage.resolve(unescape(property.value), base: link)
        }
        let image = FeedImage.resolve(p["IMAGE"].map { unescape($0.value) }, base: link)
            ?? attachment ?? FeedImage.inline(in: description, base: link)
        description = HTMLText.plain(description)

        return FetchedItem(
            sourceID: sourceID,
            guid: uid ?? urlString ?? "\(summary)-\(start.timeIntervalSince1970)",
            title: summary,
            link: link,
            published: nil,
            summary: String(description.prefix(RSSParser.maxSummaryLength)),
            content: description.isEmpty ? nil : description,
            eventStart: start,
            eventEnd: end,
            location: p["LOCATION"].map { unescape($0.value) }.flatMap { $0.isEmpty ? nil : $0 },
            hasFreeFood: EventPlanning.hasFreeFood(categories: categories, title: summary, description: description),
            isAllDay: isAllDay,
            imageURL: image
        )
    }
}
