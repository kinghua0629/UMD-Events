import Foundation
import Testing

@testable import UMDEvents

@MainActor
struct CampusAnswersTests {
    /// Fri 2026-12-25 13:00 in College Park
    private let now = Date(timeIntervalSince1970: 1_798_221_600)

    private func event(_ title: String, hours: Double, food: Bool = false, cancelled: Bool = false) throws -> Article {
        let source = try #require(DefaultSources.all.first { $0.category == .events })
        let article = Article(
            item: FetchedItem(sourceID: source.id, guid: title, title: title, summary: "",
                              eventStart: now.addingTimeInterval(hours * 3600), location: "Stamp", hasFreeFood: food),
            source: source, now: now)
        article.isCancelled = cancelled
        return article
    }

    private func story(_ title: String, hoursAgo: Double) throws -> Article {
        let source = try #require(DefaultSources.all.first { $0.category == .news && $0.id != CampusFeeds.alertsID })
        return Article(
            item: FetchedItem(sourceID: source.id, guid: title, title: title,
                              published: now.addingTimeInterval(-hoursAgo * 3600), summary: ""),
            source: source, now: now)
    }

    @Test func listsEventsOfTheDay() throws {
        let events = try [event("Later", hours: 5), event("Soon", hours: 1), event("Gone", hours: 2, cancelled: true),
                          event("Saturday", hours: 24), event("Over", hours: -3)]
        let today = CampusAnswers.events(events, day: .today, disabled: [], now: now)
        #expect(today.rows.map(\.title) == ["Soon", "Later"])
        #expect(today.text.contains("2"))
        #expect(today.text.contains("Stamp"))
        #expect(CampusAnswers.events(events, day: .tomorrow, disabled: [], now: now).rows.map(\.title) == ["Saturday"])
        #expect(CampusAnswers.events(events, day: .weekend, disabled: [], now: now).rows.map(\.title) == ["Saturday"])
    }

    @Test func offersTheNextEventOnAnEmptyDay() throws {
        let later = try event("Next Week", hours: 24 * 7)
        let answer = CampusAnswers.events([later], day: .today, disabled: [], now: now)
        #expect(answer.rows.map(\.title) == ["Next Week"])
        #expect(answer.text.contains("Next Week"))
        #expect(CampusAnswers.events([later], day: .today, disabled: [later.sourceID], now: now).rows.isEmpty)
        #expect(!CampusAnswers.events([], day: .weekend, disabled: [], now: now).text.isEmpty)
    }

    @Test func findsFreeFoodAndRecentNews() throws {
        let events = try [event("Talk", hours: 1), event("Pizza Night", hours: 30, food: true)]
        #expect(CampusAnswers.freeFood(events, disabled: [], now: now).rows.map(\.title) == ["Pizza Night"])
        let stories = try (1...7).map { try story("Story \($0)", hoursAgo: Double($0)) }
        let news = CampusAnswers.news((stories + events).shuffled(), disabled: [], now: now)
        #expect(news.rows.map(\.title) == (1...5).map { "Story \($0)" })
        #expect(news.text.contains("Story 3") && !news.text.contains("Story 4"))
        #expect(CampusAnswers.news(events, disabled: [], now: now).rows.isEmpty)
    }

    @Test func findsTheNextClassAcrossTheBreak() throws {
        let section = ClassSection(
            course: "CMSC132", number: "0101", term: "202701", instructors: [],
            meetings: [.init(weekdays: [2, 4, 6], start: 660, end: 710, place: "IRB 0324")])
        let first = CampusAnswers.nextClass([section], now: now)
        #expect(first.building?.id == "432")
        #expect(first.answer.text.contains("CMSC132") && first.answer.text.contains("Brendan Iribe Center 0324"))
        // Wed 2027-01-27, the first day of classes, 11:20
        let during = try #require(ICalParser.parseDate("20270127T112000", params: ["TZID": "America/New_York"]))
        #expect(CampusAnswers.nextClass([section], now: during).answer.text != first.answer.text)
        #expect(CampusAnswers.nextClass([section], now: during).answer.text.contains("11:50"))
        #expect(CampusAnswers.nextClass([], now: now).building == nil)
    }

    @Test func siriFindsBuildings() async throws {
        let query = BuildingQuery()
        #expect(try await query.entities(matching: "iribe").map(\.id) == ["432"])
        #expect(try await query.entities(for: ["432", "none"]).map(\.id) == ["432"])
        #expect(try await query.suggestedEntities().count == CampusBuilding.all.count)
    }
}
