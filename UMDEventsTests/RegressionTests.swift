import EventKit
import Foundation
import FoundationModels
import SwiftData
import Testing

@testable import UMDEvents

/// One test per bug found in the 2026-12-25 review (wiki/improvement-backlog.md).
struct RegressionTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let source = FeedSource(
        id: "cs", name: "CS", url: URL(string: "https://example.edu/feed")!, kind: .rss, category: .department)

    private func item(_ guid: String, published: Date? = nil, start: Date? = nil) -> FetchedItem {
        FetchedItem(
            sourceID: source.id, guid: guid, title: guid, link: URL(string: "https://example.edu/\(guid)"),
            published: published, summary: "", eventStart: start)
    }

    @Test func oldStoriesStillInTheFeedAreNotReinserted() async throws {
        let container = try ModelContainer(
            for: Article.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let pipeline = RefreshPipeline(modelContainer: container)
        let known: Set = [source.id]
        let day = 86_400.0
        func refresh(_ guids: [String], day offset: Double, ok: Bool = true) async -> Int {
            let result = FetchResult(
                items: guids.map { item($0, published: now) }, succeededSourceIDs: ok ? [source.id] : [])
            return await pipeline.store(
                result, sources: [source], knownSourceIDs: known, now: now.addingTimeInterval(offset * day)).newCount
        }
        func stored() throws -> Set<String> {
            Set(try ModelContext(container).fetch(FetchDescriptor<Article>()).map(\.title))
        }
        #expect(await refresh(["listed", "dropped"], day: 0) == 2)
        // A failed download must not count as "no longer listed".
        #expect(await refresh([], day: 61, ok: false) == 0)
        #expect(try stored() == ["listed", "dropped"])
        #expect(await refresh(["listed"], day: 61) == 0)
        #expect(try stored() == ["listed"])
        #expect(await refresh(["listed"], day: 61) == 0)
    }

    @Test @MainActor func reenabledSourceStartsWithoutNotifying() throws {
        let suite = "RegressionTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AppSettings(defaults: defaults)
        settings.knownSourceIDs = [source.id, "other"]
        settings.setEnabled(source, false)
        #expect(!settings.isEnabled(source))
        settings.setEnabled(source, true)
        #expect(settings.isEnabled(source))
        #expect(settings.knownSourceIDs == ["other"])
    }

    @Test func disabledSourcesAreHiddenExceptBookmarks() {
        let article = Article(item: item("a", published: now), source: source, now: now)
        #expect(FeedFilters().matches(article, searchText: "", now: now, disabledSourceIDs: ["other"]))
        #expect(!FeedFilters().matches(article, searchText: "", now: now, disabledSourceIDs: [source.id]))
        article.isSaved = true
        #expect(!FeedFilters().matches(article, searchText: "", now: now, disabledSourceIDs: [source.id]))
        #expect(
            FeedFilters(savedOnly: true).matches(article, searchText: "", now: now, disabledSourceIDs: [source.id]))
    }

    @Test func mixedListsPutTheNearestFirst() {
        let hour = 3600.0
        let all = [
            Article(item: item("next week", start: now.addingTimeInterval(150 * hour)), source: source, now: now),
            Article(item: item("yesterday", published: now.addingTimeInterval(-24 * hour)), source: source, now: now),
            Article(item: item("tonight", start: now.addingTimeInterval(3 * hour)), source: source, now: now),
            Article(item: item("just in", published: now.addingTimeInterval(-hour)), source: source, now: now),
        ]
        let sorted = all.sorted { $0.distance(from: now) < $1.distance(from: now) }
        #expect(sorted.map(\.title) == ["just in", "tonight", "yesterday", "next week"])
    }

    @Test func temporaryPageFailuresAreRetriedForADay() {
        let article = Article(item: item("a"), source: source, now: now)
        article.finishEnrichment(.retryLater, now: now.addingTimeInterval(3600))
        #expect(!article.enriched)
        article.finishEnrichment(.retryLater, now: now.addingTimeInterval(90_000))
        #expect(article.enriched)

        let missing = Article(item: item("b"), source: source, now: now)
        missing.finishEnrichment(.unavailable, now: now)
        #expect(missing.enriched)

        for error: any Error in [
            CancellationError(), URLError(.notConnectedToInternet), URLError(.timedOut), FeedError.badStatus(503),
        ] { #expect(FeedError.isTemporary(error)) }
        for error: any Error in [URLError(.badURL), FeedError.badStatus(404), FeedError.unparseable] {
            #expect(!FeedError.isTemporary(error))
        }
    }

    @Test func cancelledSummariesAreNotFailedAttempts() {
        let context = LanguageModelSession.GenerationError.Context(debugDescription: "")
        #expect(Summarizer.isTemporary(CancellationError()))
        #expect(Summarizer.isTemporary(LanguageModelSession.GenerationError.rateLimited(context)))
        #expect(!Summarizer.isTemporary(LanguageModelSession.GenerationError.guardrailViolation(context)))
        #expect(!Summarizer.isTemporary(FeedError.unparseable))
    }

    @Test func listingDateBeforeALinkIsUsed() throws {
        let html = """
            <div class="card"><a href="/news/story/first"><img src="a.png"></a>
            <p class="meta--publish-data">December 16, 2026</p><a href="/news/story/first"><h2>First story headline</h2></a>
            <a href="/news/story/first" aria-label="Read more about First story headline">Read More</a></div>
            <div class="card"><a href="/news/story/second"><h2>Second story headline</h2></a><p>December 1, 2026</p></div>
            <div class="card"><a href="/news/story/third"><h2>Third story headline</h2></a></div>
            """
        let clark = try #require(DefaultSources.all.first { $0.id == "umd-eng" })
        guard case .htmlList(let rule) = clark.kind else { Issue.record("expected htmlList"); return }
        let items = HTMLListScraper.parse(html, baseURL: clark.url, rule: rule, sourceID: clark.id)
        let date = ISO8601DateFormatter().date(from: "2026-12-16T17:00:00Z")
        #expect(items.map(\.title) == ["First story headline", "Second story headline", "Third story headline"])
        // The second card's date must not leak into the third.
        #expect(items.map(\.published) == [date, nil, nil])

        // Stories stored before the fix pick the date up on the next refresh.
        let article = Article(item: item("a"), source: source, now: now)
        article.applyListingDate(date, now: now)
        #expect(article.published == date)
        #expect(!article.dateIsEstimated)
        article.applyListingDate(now, now: now)
        #expect(article.published == date)
    }

    @Test @MainActor func allDayCalendarEntriesDoNotBlockTheDay() {
        let event = EKEvent(eventStore: EKEventStore())
        event.title = "Holiday"
        event.startDate = now
        event.endDate = now.addingTimeInterval(3600)
        #expect(CalendarAccess.block(for: event)?.title == "Holiday")
        event.isAllDay = true
        #expect(CalendarAccess.block(for: event) == nil)
    }

    @Test func everyCategoryIsReachableWithinFiveTabs() {
        // All, News, Search, Events and More.
        #expect(Set(FeedCategory.allCases.map(AppTab.containing)) == [.category(.news), .category(.events), .more])
    }
}
