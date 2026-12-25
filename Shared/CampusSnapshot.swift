import Foundation

struct CampusSnapshot: Codable, Equatable {
    static let kind = "CampusAgenda"
    static let group = "group.com.kinghua.UMDEvents"
    static var file: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appendingPathComponent("campus-agenda.json")
    }

    struct Story: Codable, Equatable {
        let id: String
        let title: String

        var url: URL? {
            var parts = URLComponents()
            parts.scheme = "umdevents"
            parts.host = "article"
            parts.queryItems = [URLQueryItem(name: "id", value: id)]
            return parts.url
        }
    }

    struct Event: Codable, Equatable {
        let story: Story
        let start: Date
        let location: String?
        let freeFood: Bool
        /// Only the date is known. Optional so older snapshots still decode.
        var allDay: Bool?

        /// "Thu 12:00" is only clear for the coming days. Events are listed up to two months ahead,
        /// so later ones show the date instead of the weekday.
        func timeFormat(at now: Date) -> Date.FormatStyle {
            var style = Date.FormatStyle.dateTime
            if allDay == true {
                style.timeZone = TimeZone(identifier: "America/New_York") ?? .current
            } else {
                style = style.hour().minute()
            }
            return start.timeIntervalSince(now) < 6 * 86_400
                ? style.weekday(.abbreviated) : style.month(.abbreviated).day()
        }
    }

    let events: [Event]
    let news: Story?

    static func articleID(from url: URL) -> String? {
        guard url.scheme == "umdevents", url.host == "article",
            let id = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "id" })?.value,
            id.contains("|")
        else { return nil }
        return id
    }

    func next(at date: Date) -> Event? { events.first { $0.start > date } }

    func changes(from now: Date) -> [Date] {
        // A single timeline entry per start time, including the final empty state.
        [now] + Set(events.map(\.start).filter { $0 > now }).sorted()
    }
}
