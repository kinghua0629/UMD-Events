import Foundation
import SwiftData
import Testing

@testable import UMDEvents

struct CampusFeedTests {
    /// Fri 2026-12-25 13:00 in College Park
    private let now = Date(timeIntervalSince1970: 1_798_221_600)

    private func campus(_ text: String) throws -> Date {
        try #require(ICalParser.parseDate(text, params: [:]))
    }

    // MARK: Classes

    private let cmsc132 = """
        [{"course":"CMSC132","section_id":"CMSC132-0101","semester":"202701","number":"0101","seats":"28","meetings":[
        {"days":"MWF","room":"0324","building":"IRB","classtype":"","start_time":"11:00am","end_time":"11:50am"},
        {"days":"TuTh","room":"3120","building":"CSI","classtype":"Discussion","start_time":"12:00pm","end_time":"12:50pm"},
        {"days":"","room":"ONLINE","building":"","classtype":"","start_time":"","end_time":""}],
        "open_seats":"0","waitlist":"0","instructors":["Pedram Sadeghian"]}]
        """

    @Test func readsSections() throws {
        let section = try #require(try CourseCatalog.parse(Data(cmsc132.utf8)).first)
        #expect(section.id == "202701|CMSC132-0101")
        #expect(section.meetings.map(\.weekdays) == [[2, 4, 6], [3, 5]])
        #expect(section.meetings.map(\.start) == [660, 720])
        #expect(section.meetings.first?.place == "IRB 0324")
        #expect(CourseCatalog.weekdays("MTuWThF") == [2, 3, 4, 5, 6])
        #expect(CourseCatalog.minutes("12:05am") == 5)
        #expect(CourseCatalog.minutes("") == nil)
    }

    @Test func understandsCourseCodes() {
        #expect(CourseCatalog.query("cmsc 132") == .init(course: "CMSC132"))
        #expect(CourseCatalog.query("CMSC132-0101") == .init(course: "CMSC132", number: "0101"))
        #expect(CourseCatalog.query("cmsc389n 0101 ") == .init(course: "CMSC389N", number: "0101"))
        #expect(CourseCatalog.query("calculus") == nil)
    }

    @Test func classesConflictOnlyWhileInSession() throws {
        let sections = try CourseCatalog.parse(Data(cmsc132.utf8))
        let window = try campus("20270101")..<campus("20270601")
        let schedule = Schedule(window: window, blocks: Schedule.classBlocks(sections, in: window))
        func status(_ start: String) throws -> Schedule.Status {
            schedule.status(start: try campus(start), end: nil, url: nil)
        }
        #expect(try status("20270127T113000") == .conflict("CMSC132"))  // first day, a Wednesday
        #expect(try status("20270125T113000") == .available)  // Monday before classes start
        #expect(try status("20270317T113000") == .available)  // spring break
        #expect(try status("20270322T113000") == .conflict("CMSC132"))  // after the clocks change
        #expect(try status("20270322T115500") == .shortBreak(5))
        #expect(try status("20270512T113000") == .available)  // reading day
    }

    @Test func termDatesAreConsistent() throws {
        #expect(AcademicTerm.current(now: now).first?.id == "202612")
        for term in AcademicTerm.all {
            #expect(term.first < term.last)
            for pause in term.breaks {
                #expect(pause.count == 2 && pause[0] <= pause[1] && term.first < pause[0] && pause[1] < term.last)
            }
            for day in [term.first, term.last] {
                let date = try campus(day.replacingOccurrences(of: "-", with: ""))
                #expect(!AcademicTerm.campusCalendar.isDateInWeekend(date), "\(day)")
            }
        }
    }

    @Test @MainActor func classesPersistAndReplaceTheSameCourse() throws {
        let defaults = try #require(UserDefaults(suiteName: #function))
        defaults.removePersistentDomain(forName: #function)
        defer { defaults.removePersistentDomain(forName: #function) }
        var section = try #require(try CourseCatalog.parse(Data(cmsc132.utf8)).first)
        let settings = AppSettings(defaults: defaults)
        #expect(settings.classes.isEmpty && settings.notifySafetyAlerts)
        settings.addClass(section)
        section.number = "0201"
        settings.addClass(section)
        #expect(AppSettings(defaults: defaults).classes.map(\.number) == ["0201"])
    }

    // MARK: Games

    private let games = """
        BEGIN:VEVENT
        UID:home
        DTSTART:20270102T230000Z
        LOCATION:College Park\\, MD, XFINITY Center
        SUMMARY:Maryland Men's Basketball vs #9 UCLA
        DESCRIPTION:Maryland Men's Basketball vs #9 UCLA\\nTV: FOX\\nStreaming Video: https://example.com/live
        URL:https://admin.umterps.com/calendar.aspx?game_id=1&amp;sport_id=5
        END:VEVENT
        BEGIN:VEVENT
        UID:away
        DTSTART:20270103T230000Z
        LOCATION:Iowa City\\, IA
        SUMMARY:Maryland Wrestling at Iowa
        END:VEVENT
        BEGIN:VEVENT
        UID:show
        DTSTART:20270103T230000Z
        LOCATION:College Park\\, MD / GrillMarX
        SUMMARY:Maryland Maryland Broadcasting  Talking Terps
        END:VEVENT
        BEGIN:VEVENT
        UID:tba
        DTSTART;VALUE=DATE:20261225
        LOCATION:College Park\\, MD
        SUMMARY:[W] Maryland Softball vs Penn State
        END:VEVENT
        """

    @Test func keepsHomeGames() throws {
        let parsed = ICalParser.parse(games, sourceID: CampusFeeds.gamesID, now: now)
        let items = CampusFeeds.adjust(parsed, sourceID: CampusFeeds.gamesID, now: now)
        #expect(items.map(\.guid) == ["tba", "home"])
        let home = try #require(items.last)
        #expect(home.location == "XFINITY Center")
        #expect(home.summary == "TV: FOX")
        #expect(home.link?.absoluteString == "https://umterps.com/calendar.aspx?game_id=1&sport_id=5")
        #expect(items.first?.title == "Maryland Softball vs Penn State")
        // A saved game that moves away still gets its update.
        let tracked = CampusFeeds.adjust(
            parsed, sourceID: CampusFeeds.gamesID, now: now, trackedIDs: ["\(CampusFeeds.gamesID)|away"])
        #expect(tracked.map(\.guid).contains("away"))
    }

    @Test @MainActor func datesWithoutATimeAreNotMidnight() throws {
        let item = try #require(ICalParser.parse(games, sourceID: "g", now: now).first)
        #expect(item.isAllDay)
        let source = FeedSource(
            id: "g", name: "Games", url: URL(string: "https://example.edu")!, kind: .ical, category: .events)
        let article = Article(item: item, source: source, now: now)
        article.isSaved = true
        #expect(article.eventDetails.contains("25") && !article.eventDetails.contains("00"))
        #expect(EventReminders.fireDate(for: article, lead: 900, now: now.addingTimeInterval(-86_400 * 3)) == nil)
        let window = now.addingTimeInterval(-86_400)..<now.addingTimeInterval(86_400)
        let busy = Schedule(window: window, blocks: [.init(start: now, end: now + 60, title: "Exam", url: nil)])
        #expect(article.scheduleStatus(in: busy) == .unknown)
        let event = CampusSnapshot.Event(
            story: .init(id: "g|tba", title: ""), start: try #require(item.eventStart), location: nil, freeFood: false,
            allDay: true)
        #expect(event.start.formatted(event.timeFormat(at: now)) == event.start.formatted(.dateTime.weekday(.abbreviated).onCampus))
    }

    // MARK: Alerts

    private func alertFeed(_ entries: [(guid: String, title: String, date: String)]) -> String {
        "<rss><channel>" + entries.map {
            "<item><title>\($0.title)</title><pubDate>\($0.date)</pubDate><guid>\($0.guid)</guid><description>&lt;head&gt;&lt;title&gt;Banner&lt;/title&gt;&lt;/head&gt;&lt;p&gt;\(String(repeating: "Avoid the area. ", count: 100))&lt;/p&gt;</description></item>"
        }.joined()
    }

    private func alerts(_ entries: [(guid: String, title: String, date: String)]) throws -> [FetchedItem] {
        // Cut off in the middle of an item, as the limited download does.
        let data = Data((alertFeed(entries) + "<item><title>Cut o").utf8)
        let items = try RSSParser.parse(data, sourceID: CampusFeeds.alertsID, maxSummaryLength: RSSParser.maxContentLength)
        return CampusFeeds.adjust(items, sourceID: CampusFeeds.alertsID, now: now)
    }

    @Test func readsRecentAlertsInFull() throws {
        let items = try alerts([
            ("new", "UMD Safety Notice - Burglary", "Fri, 25 Dec 2026 08:55:06 EST"),
            ("test", "UMD Alert Test", "Wed, 02 Dec 2026 11:55:06 EST"),
            ("old", "UMD ALERT: Gas leak", "Sun, 08 Mar 2026 00:25:03 EST"),
        ])
        #expect(items.map(\.guid) == ["new"])
        #expect(items.first?.summary.count == 1_599)
        #expect(items.first?.summary.hasPrefix("Avoid") == true)
    }

    @Test func onlyFreshAlertsNotify() async throws {
        let container = try ModelContainer(
            for: Article.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let pipeline = RefreshPipeline(modelContainer: container)
        let source = try #require(DefaultSources.all.first { $0.id == CampusFeeds.alertsID })
        var fetched = FetchResult(succeededSourceIDs: [source.id])
        fetched.items = try alerts([("backlog", "UMD Notice", "Fri, 25 Dec 2026 07:00:00 EST")])
        let first = await pipeline.store(fetched, sources: [source], knownSourceIDs: [], now: now)
        #expect(first.newCount == 1 && first.newAlerts.isEmpty)

        fetched.items = try alerts([
            ("fresh", "UMD ALERT: Stay inside", "Fri, 25 Dec 2026 12:30:00 EST"),
            ("missed", "UMD Alert: Low steam", "Mon, 21 Dec 2026 12:30:00 EST"),
        ])
        let second = await pipeline.store(fetched, sources: [source], knownSourceIDs: [source.id], now: now)
        #expect(second.newAlerts.map(\.id) == ["umd-alerts|fresh"])
        let pending = try ModelContext(container).fetchCount(FetchDescriptor<Article>(predicate: #Predicate { !$0.notified }))
        #expect(pending == 0)
        let again = await pipeline.store(fetched, sources: [source], knownSourceIDs: [source.id], now: now)
        #expect(again.newAlerts.isEmpty)
    }
}
