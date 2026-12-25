import Foundation
import SwiftData
import Testing

@testable import UMDEvents

struct EventPlanningTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let url = URL(string: "https://terplink.umd.edu/event/123?a=1&b=2")!

    private func schedule(_ blocks: [Schedule.Block]) -> Schedule {
        Schedule(window: now.addingTimeInterval(-86400)..<now.addingTimeInterval(86400), blocks: blocks)
    }

    @Test func repeatedCategoriesAndFoldedFoodLabels() {
        let ics = """
            BEGIN:VEVENT
            UID:one
            CATEGORIES:Club
            CATEGORIES:Arts,Free Fo
             od
            SUMMARY:Welcome
            DTSTART:20270115T090000Z
            END:VEVENT
            BEGIN:VEVENT
            UID:two
            SUMMARY:Discussion
            DTSTART:20270115T100000Z
            END:VEVENT
            """
        let items = ICalParser.parse(ics, sourceID: "events", now: now)
        #expect(items.map(\.hasFreeFood) == [true, false])
    }

    @Test func foodDetectionUsesExplicitEvidence() {
        for text in ["Free Pizza!", "Come for complimentary refreshments.", "FREE FOOD", "Free snacks provided"] {
            #expect(EventPlanning.hasFreeFood(categories: [], title: "", description: text))
        }
        for text in ["Gluten-free pizza", "No free food.", "Free admission", "Food drive", "Lunch for $5"] {
            #expect(!EventPlanning.hasFreeFood(categories: [], title: text, description: ""))
        }
    }

    @Test func boundaryAndTravelTime() {
        let busy = Schedule.Block(start: now.addingTimeInterval(-600), end: now, title: "CMSC132", url: nil)
        let calendar = schedule([busy])
        #expect(calendar.status(start: now, end: nil, url: url) == .shortBreak(0))
        #expect(calendar.status(start: now.addingTimeInterval(600), end: nil, url: url) == .shortBreak(10))
        #expect(calendar.status(start: now.addingTimeInterval(900), end: nil, url: url) == .available)
        #expect(calendar.status(start: now.addingTimeInterval(-60), end: nil, url: nil) == .conflict("CMSC132"))
        #expect(calendar.status(start: now.addingTimeInterval(86400), end: nil, url: nil) == .unknown)
    }

    @Test func existingEventDoesNotMaskAnotherConflict() {
        let existing = Schedule.Block(start: now, end: now.addingTimeInterval(3600), title: "Meeting", url: url)
        let course = Schedule.Block(
            start: now.addingTimeInterval(1800), end: now.addingTimeInterval(5400),
            title: "MATH141", url: nil)
        #expect(schedule([existing]).status(start: now, end: nil, url: url) == .alreadyAdded)
        #expect(schedule([existing, course]).status(start: now, end: nil, url: url) == .conflict("MATH141"))
        #expect(schedule([course]).status(start: now, end: course.start, url: nil) == .available)
    }

    @Test func filtersComposeAndSavedEventsSurviveExpiry() throws {
        let source = try #require(DefaultSources.all.first { $0.category == .events })
        let item = FetchedItem(
            sourceID: source.id, guid: "one", title: "Robotics", summary: "",
            eventStart: now, hasFreeFood: true)
        let article = Article(item: item, source: source, now: now)
        let filters = FeedFilters(freeFoodOnly: true, fitsSchedule: true)
        #expect(!filters.matches(article, searchText: "", now: now))
        #expect(filters.matches(article, searchText: "robot", now: now, schedule: schedule([])))
        article.hasFreeFood = false
        #expect(!filters.matches(article, searchText: "", now: now, schedule: schedule([])))
        article.isSaved = true
        let later = now.addingTimeInterval(3600)
        #expect(!FeedFilters().matches(article, searchText: "", now: later))
        #expect(FeedFilters(savedOnly: true).matches(article, searchText: "", now: later))
    }

    @Test func reschedulePreservesUserStateAndInvalidatesOldSummary() throws {
        let source = try #require(DefaultSources.all.first { $0.category == .events })
        var item = FetchedItem(sourceID: source.id, guid: "same", title: "Talk", summary: "", eventStart: now)
        let article = Article(item: item, source: source, now: now)
        article.isSaved = true
        article.notified = true
        article.isRead = true
        article.aiSummary = "Old time"
        article.updateEvent(from: item)
        #expect(article.aiSummary != nil)
        item.eventStart = now.addingTimeInterval(1800)
        item.location = "STAMP"
        item.hasFreeFood = true
        article.updateEvent(from: item)
        #expect(article.eventStart == item.eventStart)
        #expect(article.location == "STAMP")
        #expect(article.hasFreeFood)
        #expect(article.aiSummary == nil)
        #expect(article.isSaved && article.isRead && article.notified)
    }

    @Test func widgetTimelineSkipsSimultaneousStartsAndRoundTripsLinks() throws {
        let story = CampusSnapshot.Story(id: "terp|\(url.absoluteString)#part", title: "Talk")
        let first = CampusSnapshot.Event(
            story: story, start: now.addingTimeInterval(60), location: nil, freeFood: false)
        let last = CampusSnapshot.Event(story: story, start: now.addingTimeInterval(120), location: nil, freeFood: true)
        let snapshot = CampusSnapshot(events: [first, first, last], news: nil)
        #expect(snapshot.changes(from: now) == [now, first.start, last.start])
        #expect(snapshot.next(at: first.start) == last)
        #expect(snapshot.next(at: last.start) == nil)
        let link = try #require(story.url)
        #expect(CampusSnapshot.articleID(from: link) == story.id)
        #expect(CampusSnapshot.articleID(from: url) == nil)
        #expect(try JSONDecoder().decode(CampusSnapshot.self, from: JSONEncoder().encode(snapshot)) == snapshot)
    }

    @Test func mapLinksEncodeRoomAndSkipVirtualEvents() throws {
        let link = try #require(EventPlanning.mapURL(location: "Arts & Humanities #2"))
        #expect(link.host == "maps.apple.com")
        #expect(
            URLComponents(url: link, resolvingAgainstBaseURL: false)?.queryItems?.first?.value
                == "Arts & Humanities #2, College Park, MD")
        #expect(EventPlanning.mapURL(location: "Zoom") == nil)
    }

    @Test func trackedChangesIncludeCancellationsAndMovesOutsideWindow() throws {
        let ics = """
            BEGIN:VEVENT
            UID:cancel
            STATUS:CANCELLED
            END:VEVENT
            BEGIN:VEVENT
            UID:moved
            SUMMARY:Moved Talk
            DTSTART:20270415T090000Z
            END:VEVENT
            """
        #expect(ICalParser.parse(ics, sourceID: "events", now: now).isEmpty)
        let changes = ICalParser.parse(
            ics, sourceID: "events", now: now, trackedIDs: ["events|cancel", "events|moved"])
        #expect(changes.map(\.guid) == ["cancel", "moved"])
        let cancellation = try #require(changes.first)
        let source = try #require(DefaultSources.all.first { $0.category == .events })
        let article = Article(
            item: FetchedItem(
                sourceID: "events", guid: "cancel", title: "Original", summary: "",
                eventStart: now), source: source, now: now)
        article.isSaved = true
        article.updateEvent(from: cancellation)
        #expect(article.isCancelled)
        #expect(article.title == "Original")
        #expect(!FeedFilters().matches(article, searchText: "", now: now))
        #expect(FeedFilters(savedOnly: true).matches(article, searchText: "", now: now))
    }

    @Test func campusDaysAndWeekendUseEasternTime() throws {
        let source = try #require(DefaultSources.all.first { $0.category == .events })
        // Friday at 03:00 EST. Saturday at 04:00 UTC is still Friday on campus.
        let article = Article(
            item: FetchedItem(
                sourceID: source.id, guid: "plan", title: "Talk", summary: "",
                eventStart: now.addingTimeInterval(20 * 3600)), source: source)
        #expect(FeedFilters(period: .today).matches(article, searchText: "", now: now))
        #expect(!FeedFilters(period: .weekend).matches(article, searchText: "", now: now))
        article.eventStart = now.addingTimeInterval(21 * 3600)
        #expect(FeedFilters(period: .tomorrow).matches(article, searchText: "", now: now))
        #expect(FeedFilters(period: .weekend).matches(article, searchText: "", now: now))
        article.eventStart = now.addingTimeInterval(69 * 3600)
        #expect(!FeedFilters(period: .weekend).matches(article, searchText: "", now: now))
    }

    @Test @MainActor func widgetOnlyReceivesEnabledPublicUpcomingEvents() throws {
        let container = try ModelContainer(
            for: Article.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let source = try #require(DefaultSources.all.first { $0.category == .events })
        var personal = source
        personal.id = "personal"
        personal.isCustom = true
        let context = container.mainContext
        for (id, feed) in [("public", source), ("private", personal), ("cancelled", source), ("past", source)] {
            let item = FetchedItem(
                sourceID: feed.id, guid: id, title: id, summary: "",
                eventStart: now.addingTimeInterval(id == "past" ? -3600 : 3600), hasFreeFood: true)
            let article = Article(item: item, source: feed)
            article.isSaved = true
            article.isCancelled = id == "cancelled"
            context.insert(article)
        }
        try context.save()
        let snapshot = try WidgetPublisher.snapshot(container: container, sources: [source, personal], now: now)
        #expect(snapshot.events.map { $0.story.title } == ["public"])
        #expect(snapshot.events.first?.freeFood == true)
        let disabled = try WidgetPublisher.snapshot(container: container, sources: [personal], now: now)
        #expect(disabled.events.isEmpty)
        let reloaded = try ModelContext(container).fetch(FetchDescriptor<Article>())
        #expect(reloaded.count == 4)
        #expect(reloaded.allSatisfy { $0.isSaved })
    }
}
