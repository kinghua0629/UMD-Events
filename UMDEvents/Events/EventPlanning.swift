import Foundation

enum EventPlanning {
    /// How far ahead events are listed and checked against the calendar. TerpLink publishes about six weeks.
    static let horizon: TimeInterval = 60 * 86_400

    // A single fallback duration keeps calendar drafts, conflict checks and expiry consistent.
    static func end(start: Date, end: Date?) -> Date {
        if let end, end > start { return end }
        return start.addingTimeInterval(3600)
    }

    static func hasFreeFood(categories: [String], title: String, description: String) -> Bool {
        if categories.contains(where: { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "free food" }
        ) {
            return true
        }
        // Use the organizer's words, never an AI summary. Avoid "gluten-free pizza" and "food drive".
        let text = (title + "\n" + description).lowercased()
        let pattern =
            #"(?<![\w-])(?:free|complimentary)\s+(?:food|pizza|snacks?|lunch|breakfast|dinner|meals?|refreshments|donuts?|doughnuts?|cookies?|ice cream)\b(?!\s+(?:drive|pantry|distribution|bank|sale)\b)"#
        let negation = #"\b(?:no|without|not|won't|isn't|don't|cannot|can't)\b[^.!?\n]{0,40}$"#
        var remainder = text[...]
        while let match = remainder.range(of: pattern, options: .regularExpression) {
            if remainder[..<match.lowerBound].range(of: negation, options: .regularExpression) == nil {
                return true
            }
            remainder = remainder[match.upperBound...]
        }
        return false
    }

    static func mapURL(location: String) -> URL? {
        let name = location.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty,
            name.range(
                of: #"(?i)\b(zoom|virtual|online|tba|tbd|https?|webex)\b"#,
                options: .regularExpression) == nil
        else { return nil }
        var components = URLComponents(string: "https://maps.apple.com/")
        components?.queryItems = [URLQueryItem(name: "q", value: name + ", College Park, MD")]
        return components?.url
    }
}

struct Schedule {
    struct Block {
        let start: Date
        let end: Date
        let title: String
        let url: URL?
        /// Classes only, like "IRB 0324".
        var place: String?
    }

    enum Status: Equatable {
        case available
        case conflict(String)
        case shortBreak(Int)
        case alreadyAdded, unknown
        var fits: Bool {
            switch self {
            case .available, .shortBreak: true
            default: false
            }
        }
    }

    let window: Range<Date>
    let blocks: [Block]

    func status(start: Date, end: Date?, url: URL?) -> Status {
        let finish = EventPlanning.end(start: start, end: end)
        guard start >= window.lowerBound, finish <= window.upperBound else { return .unknown }
        var lastEnd: Date?
        var added = false
        for block in blocks {
            if block.start < finish && start < block.end {
                if let url, url == block.url, start == block.start {
                    added = true
                    continue
                }
                return .conflict(block.title)
            }
            if block.end <= start { lastEnd = max(lastEnd ?? .distantPast, block.end) }
        }
        if added { return .alreadyAdded }
        if let lastEnd, start.timeIntervalSince(lastEnd) < 900 {
            return .shortBreak(Int(start.timeIntervalSince(lastEnd) / 60))
        }
        return .available
    }
}
