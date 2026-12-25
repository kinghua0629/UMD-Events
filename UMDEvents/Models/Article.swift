import Foundation
import SwiftData

@Model
final class Article {
    @Attribute(.unique) var id: String
    var sourceID: String
    var sourceName: String
    var categoryRaw: String
    var title: String
    var linkString: String?
    var imageURL: URL?
    var published: Date
    var firstSeen: Date
    var eventStart: Date?
    var eventEnd: Date?
    var location: String?

    /// Short description from the feed (or og:description), plain text.
    var rawSummary: String
    /// Longer plain-text body used as input for summarization.
    var content: String?

    var aiHeadline: String?
    var aiSummary: String?
    var aiKeyPoints: [String] = []
    var aiLanguage: String?
    var summaryAttempts: Int = 0

    /// On-device translation of the original title/summary (see TranslationSupport).
    var translatedTitle: String?
    var translatedSummary: String?
    var translationLanguage: String?

    /// True when the feed had no date and `published` is just the first-seen time.
    var dateIsEstimated: Bool = false
    var enriched: Bool = false
    var isRead: Bool = false
    var isSaved: Bool = false
    var hasFreeFood: Bool = false
    var isCancelled: Bool = false
    /// The organizer gave a date without a time.
    var isAllDay: Bool = false
    var notified: Bool = false

    init(item: FetchedItem, source: FeedSource, now: Date = .now) {
        id = item.articleID
        sourceID = source.id
        sourceName = source.name
        categoryRaw = source.category.rawValue
        title = item.title
        linkString = item.link?.absoluteString
        imageURL = item.imageURL
        published = min(item.published ?? now, now)
        dateIsEstimated = item.published == nil && item.eventStart == nil
        firstSeen = now
        eventStart = item.eventStart
        eventEnd = item.eventEnd
        location = item.location
        hasFreeFood = item.hasFreeFood
        isAllDay = item.isAllDay
        rawSummary = item.summary
        content = item.content
    }

    enum EventChange { case cancelled, updated }

    /// Applies the organizer's edits. Returns what changed if it affects attending: time, place or cancellation.
    @discardableResult
    func updateEvent(from item: FetchedItem) -> EventChange? {
        guard item.articleID == id, eventStart != nil else { return nil }
        let wasCancelled = isCancelled
        if isCancelled != item.isCancelled { isCancelled = item.isCancelled }
        if item.isCancelled { return wasCancelled ? nil : .cancelled }
        guard item.eventStart != nil else { return nil }
        let changed = wasCancelled || eventStart != item.eventStart || eventEnd != item.eventEnd
            || location != item.location
        if title != item.title || rawSummary != item.summary || content != item.content
            || eventStart != item.eventStart || eventEnd != item.eventEnd || location != item.location {
            title = item.title
            rawSummary = item.summary
            content = item.content
            eventStart = item.eventStart
            eventEnd = item.eventEnd
            location = item.location
            aiHeadline = nil
            aiSummary = nil
            aiKeyPoints = []
            aiLanguage = nil
            summaryAttempts = 0
            translatedTitle = nil
            translatedSummary = nil
            translationLanguage = nil
        }
        if link != item.link { linkString = item.link?.absoluteString }
        if hasFreeFood != item.hasFreeFood { hasFreeFood = item.hasFreeFood }
        if isAllDay != item.isAllDay { isAllDay = item.isAllDay }
        return changed ? .updated : nil
    }

    func scheduleStatus(in schedule: Schedule?) -> Schedule.Status {
        guard let eventStart, !isAllDay, let schedule else { return .unknown }
        return schedule.status(start: eventStart, end: eventEnd, url: link)
    }

    /// Start time and place on one line, for notifications.
    var eventDetails: String {
        [eventStart?.formatted(eventTimeFormat), location].compactMap { $0 }.joined(separator: " · ")
    }

    var eventTimeFormat: Date.FormatStyle {
        let day = Date.FormatStyle.dateTime.weekday(.abbreviated).month().day()
        guard isAllDay else { return day.hour().minute() }
        // An all-day date is midnight on campus, which is the day before farther west.
        return day.onCampus
    }

    var category: FeedCategory { FeedCategory(rawValue: categoryRaw) ?? .news }
    var link: URL? { linkString.flatMap(URL.init(string:)) }
    var hasAISummary: Bool { aiSummary != nil }
    /// Safety alerts are shown word for word and never rewritten by AI.
    var isSafetyAlert: Bool { sourceID == CampusFeeds.alertsID }

    /// Summary shown when no AI summary exists.
    var fallbackSummary: String {
        if !rawSummary.isEmpty { return rawSummary }
        if let content, !content.isEmpty { return String(content.prefix(400)) }
        return ""
    }

    var displaySummary: String { aiSummary ?? fallbackSummary }

    /// True if a translation exists for the given language key.
    func hasTranslation(for languageKey: String) -> Bool {
        translationLanguage == languageKey && translatedTitle != nil
    }

    /// Title for lists: the translation into the current system language when there is one.
    var listTitle: String {
        hasTranslation(for: TranslationSupport.targetKey) ? translatedTitle ?? title : title
    }

    func apply(translatedTitle: String?, summary: String?, language: String) {
        self.translatedTitle = translatedTitle
        self.translatedSummary = summary
        translationLanguage = language
    }

    var textForSummary: String {
        if let content, content.count > rawSummary.count { return content }
        return rawSummary
    }

    /// Whether fetching the article page would add useful text or a photo.
    var needsPageFetch: Bool {
        guard category != .events, link != nil else { return false }
        return imageURL == nil || (content?.count ?? 0) < 600 || rawSummary.isEmpty || titleLooksTruncated
    }

    /// Fetches the article page if it would add something. `enriched` stays false after a temporary
    /// failure so a later refresh tries again. Stays on the caller's actor, which owns the model context.
    func enrich(isolation: isolated (any Actor)? = #isolation) async {
        guard needsPageFetch, let url = link else {
            enriched = true
            return
        }
        finishEnrichment(await ArticleTextExtractor.load(url))
    }

    func finishEnrichment(_ result: ArticlePageResult, now: Date = .now) {
        switch result {
        case .page(let page):
            apply(page: page)
            enriched = true
        case .unavailable:
            enriched = true
        case .retryLater:
            // Give up after a day so a dead site can't hold up newer stories.
            enriched = now.timeIntervalSince(firstSeen) > 86_400
        }
    }

    /// Fills in a date the listing provides for a story stored without one.
    func applyListingDate(_ date: Date?, now: Date = .now) {
        guard dateIsEstimated, let date else { return }
        published = min(date, now)
        dateIsEstimated = false
    }

    /// How far the story or event is from `now`. Orders lists that mix past news with coming events.
    func distance(from now: Date) -> TimeInterval {
        abs((eventStart ?? published).timeIntervalSince(now))
    }

    private var titleLooksTruncated: Bool { title.hasSuffix("...") || title.hasSuffix("…") }

    func apply(page: ArticlePage) {
        if let image = page.imageURL { imageURL = image }
        if page.body.count > (content?.count ?? 0) { content = page.body }
        if rawSummary.isEmpty, let description = page.description, !description.isEmpty {
            rawSummary = description
        }
        if dateIsEstimated, let date = page.published, date <= .now {
            published = date
            dateIsEstimated = false
        }
        if titleLooksTruncated, let pageTitle = page.title, !pageTitle.isEmpty {
            title = pageTitle
        }
    }

    func apply(summary: NewsSummary, language: String) {
        aiHeadline = summary.headline
        aiSummary = summary.summary
        aiKeyPoints = summary.keyPoints
        aiLanguage = language
    }
}

extension Date.FormatStyle {
    var onCampus: Date.FormatStyle {
        var style = self
        style.timeZone = ICalParser.defaultTimeZone
        return style
    }
}
