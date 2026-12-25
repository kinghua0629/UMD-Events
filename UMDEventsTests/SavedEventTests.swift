import Foundation
import SwiftData
import Testing
import UserNotifications

@testable import UMDEvents

struct SavedEventTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let source = FeedSource(
        id: "tl", name: "TerpLink", url: URL(string: "https://example.edu/events.ics")!, kind: .ical, category: .events)

    private func item(_ guid: String, start: Date, location: String? = "STAMP", cancelled: Bool = false) -> FetchedItem {
        FetchedItem(
            sourceID: source.id, guid: guid, title: guid, summary: "", eventStart: start, location: location,
            isCancelled: cancelled)
    }

    private func saved(_ guid: String, hours: Double) -> Article {
        let article = Article(item: item(guid, start: now.addingTimeInterval(hours * 3600)), source: source, now: now)
        article.isSaved = true
        return article
    }

    @Test func eventsWeeksAheadAreListedAndCheckable() {
        func event(_ uid: String, _ start: String) -> String {
            "BEGIN:VEVENT\nUID:\(uid)\nSUMMARY:\(uid)\nDTSTART:\(start)\nEND:VEVENT\n"
        }
        // `now` is 2027-01-15 08:00 UTC.
        let ics = event("month", "20270215T090000Z") + event("far", "20270401T090000Z")
        #expect(ICalParser.parse(ics, sourceID: "tl", now: now).map(\.guid) == ["month"])
        let busy = (0..<400).map { _ in event(UUID().uuidString, "20270116T090000Z") }.joined()
        #expect(ICalParser.parse(busy + ics, sourceID: "tl", now: now).last?.guid == "month")
    }

    @Test @MainActor func remindersFireBeforeSavedUpcomingEventsOnly() throws {
        let unsaved = saved("unsaved", hours: 5)
        unsaved.isSaved = false
        let cancelled = saved("cancelled", hours: 5)
        cancelled.isCancelled = true
        let events = [saved("later", hours: 48), saved("soon", hours: 2), saved("too late", hours: 0.25), unsaved, cancelled]
        let requests = EventReminders.requests(for: events, lead: 1800, now: now)
        #expect(requests.map(\.identifier) == ["reminder|tl|soon", "reminder|tl|later"])
        let first = try #require(requests.first)
        #expect(first.content.userInfo[Notifier.articleIDKey] as? String == "tl|soon")
        #expect(first.content.body.contains("STAMP"))
        let trigger = try #require(first.trigger as? UNCalendarNotificationTrigger)
        let parts = trigger.dateComponents
        #expect(parts.timeZone == .gmt)
        #expect(parts.calendar?.date(from: parts) == now.addingTimeInterval(1.5 * 3600))
        #expect(EventReminders.requests(for: events, lead: 0, now: now).isEmpty)
    }

    @Test @MainActor func remindersStayUnderTheSystemLimit() {
        let events = (1...80).map { saved("e\($0)", hours: Double($0)) }.shuffled()
        let requests = EventReminders.requests(for: events, lead: 900, now: now)
        #expect(requests.count == 60)
        #expect(requests.last?.identifier == "reminder|tl|e60")
    }

    @Test @MainActor func pipelineReportsChangesToBookmarkedEventsOnce() async throws {
        let container = try ModelContainer(
            for: Article.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let pipeline = RefreshPipeline(modelContainer: container)
        let start = now.addingTimeInterval(86_400)
        func refresh(_ items: [FetchedItem]) async -> [NotificationItem] {
            await pipeline.store(
                FetchResult(items: items, succeededSourceIDs: [source.id]), sources: [source],
                knownSourceIDs: [source.id], now: now
            ).savedChanges
        }
        #expect(await refresh([item("mine", start: start), item("other", start: start)]).isEmpty)
        // Bookmark from the main context, as the UI does, after the pipeline has already loaded the event.
        let mine = try #require(
            try container.mainContext.fetch(FetchDescriptor<Article>(predicate: #Predicate { $0.title == "mine" })).first)
        mine.isSaved = true
        try container.mainContext.save()

        #expect(await refresh([item("mine", start: start), item("other", start: start)]).isEmpty)
        let later = start.addingTimeInterval(3600)
        let moved = [item("mine", start: later), item("other", start: later)]
        #expect(await refresh(moved).map(\.id) == ["tl|mine"])
        #expect(await refresh(moved).isEmpty)
        #expect(await refresh([item("mine", start: later, location: "ESJ")]).count == 1)
        let cancelled = [item("mine", start: later, cancelled: true)]
        #expect(await refresh(cancelled).count == 1)
        #expect(await refresh(cancelled).isEmpty)
        #expect(await refresh([item("mine", start: later, location: "ESJ")]).count == 1)  // back on
    }

    @Test func widgetShowsTheDateForEventsBeyondThisWeek() {
        func text(days: Double) -> String {
            let event = CampusSnapshot.Event(
                story: .init(id: "a|b", title: "Talk"), start: now.addingTimeInterval(days * 86_400), location: nil,
                freeFood: false)
            var format = event.timeFormat(at: now)
            format.locale = Locale(identifier: "en_US")
            format.timeZone = .gmt
            return event.start.formatted(format)
        }
        // `now` is Friday 2027-01-15.
        #expect(text(days: 2).hasPrefix("Sun"))
        #expect(!text(days: 2).contains("Jan"))
        #expect(text(days: 7).hasPrefix("Jan 22"))
        #expect(text(days: 30).hasPrefix("Feb 14"))
    }

    @Test @MainActor func reminderSettingsDefaultOnAndPersist() throws {
        let suite = "SavedEventTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AppSettings(defaults: defaults)
        #expect(settings.eventReminderLead == 1800)
        #expect(settings.notifySavedChanges)
        settings.eventReminderLead = 0
        settings.notifySavedChanges = false
        let restored = AppSettings(defaults: defaults)
        #expect(restored.eventReminderLead == 0)
        #expect(!restored.notifySavedChanges)
    }
}
