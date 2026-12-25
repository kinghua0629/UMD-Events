import Foundation
import SwiftData

struct RefreshReport: Sendable {
    var newCount = 0
    var summarizedCount = 0
    var succeededSourceIDs: Set<String> = []
    var failures: [String: String] = [:]
}

/// Fetch → store → enrich/summarize → notify. Runs on its own SwiftData context so it
/// works the same from the foreground and from a background refresh task.
@ModelActor
actor RefreshPipeline {
    func refresh(sources: [FeedSource], knownSourceIDs: Set<String>,
                 notifyCategories: Set<FeedCategory>, notifySavedChanges: Bool = true,
                 notifyAlerts: Bool = true, summarizeLimit: Int) async -> RefreshReport {
        let stored = (try? modelContext.fetch(FetchDescriptor<Article>())) ?? []
        let tracked = Set(stored.filter { $0.eventStart != nil }.map(\.id))
        let fetched = await FeedFetcher().fetchAll(sources, trackedIDs: tracked)
        var report = RefreshReport(succeededSourceIDs: fetched.succeededSourceIDs, failures: fetched.failures)
        let result = store(fetched, sources: sources, knownSourceIDs: knownSourceIDs)
        report.newCount = result.newCount
        // Before the slow steps: background time may run out.
        if notifyAlerts { await Notifier.postAlerts(result.newAlerts) }
        if notifySavedChanges { await Notifier.postChanges(result.savedChanges) }

        await fillFromPages()

        report.summarizedCount = await enrichAndSummarize(limit: summarizeLimit)
        await notify(categories: notifyCategories)
        return report
    }

    // MARK: - Steps

    struct StoreResult: Sendable {
        var newCount = 0
        /// Bookmarked events that were moved or cancelled.
        var savedChanges: [NotificationItem] = []
        /// Safety alerts from the last day. They get their own notification instead of joining the digest.
        var newAlerts: [NotificationItem] = []
    }

    /// Inserts new items, updates known ones and prunes.
    func store(_ fetched: FetchResult, sources: [FeedSource], knownSourceIDs: Set<String>, now: Date = .now) -> StoreResult {
        let stored = (try? modelContext.fetch(FetchDescriptor<Article>())) ?? []
        var result = StoreResult()
        let sourcesByID = Dictionary(sources.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var byID = Dictionary(uniqueKeysWithValues: stored.map { ($0.id, $0) })
        for item in fetched.items {
            guard let source = sourcesByID[item.sourceID] else { continue }
            if let existing = byID[item.articleID] {
                if let image = item.imageURL, existing.imageURL != image { existing.imageURL = image }
                if let change = existing.updateEvent(from: item), existing.isSaved, let start = existing.eventStart,
                   EventPlanning.end(start: start, end: existing.eventEnd) > now {
                    result.savedChanges.append(NotificationItem(
                        id: existing.id, title: existing.title, body: existing.eventDetails,
                        source: change == .cancelled
                            ? String(localized: "Event Cancelled") : String(localized: "Event Updated")))
                }
                existing.applyListingDate(item.published, now: now)
                continue
            }
            guard !item.isCancelled else { continue }
            let article = Article(item: item, source: source, now: now)
            // The first time a source is fetched, don't notify for its whole backlog.
            article.notified = !knownSourceIDs.contains(source.id)
            if article.isSafetyAlert {
                if !article.notified, now.timeIntervalSince(article.published) < 86_400 {
                    result.newAlerts.append(NotificationItem(
                        id: article.id, title: article.title, body: article.rawSummary, source: article.sourceName))
                }
                article.notified = true
            }
            byID[item.articleID] = article
            modelContext.insert(article)
            result.newCount += 1
        }
        // Deleting a story its feed still lists would bring it back as new on the next refresh.
        // A source that failed this time can't tell us what it lists, so leave its stories alone.
        prune(now: now, listed: Set(fetched.items.map(\.articleID)),
              unknownSourceIDs: Set(sourcesByID.keys).subtracting(fetched.succeededSourceIDs))
        try? modelContext.save()
        return result
    }

    private func enrichAndSummarize(limit: Int) async -> Int {
        guard limit > 0 else { return 0 }
        let eventsRaw = FeedCategory.events.rawValue
        let alertsID = CampusFeeds.alertsID
        let aiAvailable = Summarizer.isAvailable

        var descriptor: FetchDescriptor<Article>
        if aiAvailable {
            descriptor = FetchDescriptor(
                predicate: #Predicate { $0.aiSummary == nil && $0.summaryAttempts < 2 && $0.categoryRaw != eventsRaw
                    && $0.sourceID != alertsID },
                sortBy: [SortDescriptor(\.published, order: .reverse)])
        } else {
            descriptor = FetchDescriptor(
                predicate: #Predicate { !$0.enriched && $0.categoryRaw != eventsRaw && $0.sourceID != alertsID },
                sortBy: [SortDescriptor(\.published, order: .reverse)])
        }
        descriptor.fetchLimit = limit
        guard let articles = try? modelContext.fetch(descriptor) else { return 0 }

        var summarized = 0
        for article in articles {
            if Task.isCancelled { break }
            if !article.enriched {
                await article.enrich()
                // Offline or interrupted: a summary of the teaser alone would become permanent.
                guard article.enriched else { continue }
            }
            if aiAvailable, !Task.isCancelled {
                do {
                    let summary = try await Summarizer.shared.summarize(title: article.title, text: article.textForSummary)
                    article.apply(summary: summary, language: Summarizer.outputLocale.identifier)
                    summarized += 1
                } catch where Summarizer.isTemporary(error) || Task.isCancelled {
                    break
                } catch {
                    article.summaryAttempts += 1
                }
            }
            try? modelContext.save()
        }
        return summarized
    }

    /// Scraped listings have no dates and some feeds leave out photos, so fetch those article pages right
    /// away (in parallel, no AI involved) to get real publish dates, photos, descriptions and body text.
    private func fillFromPages() async {
        let eventsRaw = FeedCategory.events.rawValue
        let alertsID = CampusFeeds.alertsID
        var descriptor = FetchDescriptor<Article>(
            predicate: #Predicate {
                !$0.enriched && ($0.dateIsEstimated || $0.imageURL == nil)
                    && $0.categoryRaw != eventsRaw && $0.sourceID != alertsID
            },
            sortBy: [SortDescriptor(\.published, order: .reverse)])
        descriptor.fetchLimit = 40
        guard let articles = try? modelContext.fetch(descriptor), !articles.isEmpty else { return }

        let targets = articles.compactMap { a in a.link.map { (a.id, $0) } }
        let pages = await withTaskGroup(of: (String, ArticlePageResult).self) { group in
            for (id, url) in targets {
                group.addTask { (id, await ArticleTextExtractor.load(url)) }
            }
            var result: [String: ArticlePageResult] = [:]
            for await (id, page) in group { result[id] = page }
            return result
        }
        for article in articles {
            article.finishEnrichment(pages[article.id] ?? .unavailable)
        }
        try? modelContext.save()
    }

    private func notify(categories: Set<FeedCategory>) async {
        let descriptor = FetchDescriptor<Article>(
            predicate: #Predicate { !$0.notified },
            sortBy: [SortDescriptor(\.published, order: .reverse)])
        guard let pending = try? modelContext.fetch(descriptor), !pending.isEmpty else { return }

        let aiAvailable = Summarizer.isAvailable
        let now = Date()
        var items: [NotificationItem] = []
        for article in pending {
            guard !article.isCancelled, categories.contains(article.category) else {
                article.notified = true
                continue
            }
            // Wait for the AI summary unless it can't come (or is taking too long).
            let ready = article.hasAISummary || !aiAvailable || article.summaryAttempts >= 2
                || article.category == .events || now.timeIntervalSince(article.firstSeen) > 6 * 3600
            guard ready else { continue }
            article.notified = true
            items.append(NotificationItem(id: article.id, title: article.title,
                                          body: article.displaySummary, source: article.sourceName))
        }
        try? modelContext.save()
        await Notifier.post(items)
    }

    private func prune(now: Date, listed: Set<String>, unknownSourceIDs: Set<String>) {
        let eventsRaw = FeedCategory.events.rawValue
        let cutoff = now.addingTimeInterval(-60 * 86_400)
        let old = (try? modelContext.fetch(FetchDescriptor<Article>(
            predicate: #Predicate { !$0.isSaved && $0.categoryRaw != eventsRaw && $0.firstSeen < cutoff }))) ?? []
        for article in old where !listed.contains(article.id) && !unknownSourceIDs.contains(article.sourceID) {
            modelContext.delete(article)
        }

        let eventCutoff = now.addingTimeInterval(-86_400)
        let events = (try? modelContext.fetch(FetchDescriptor<Article>(predicate: #Predicate { $0.categoryRaw == eventsRaw }))) ?? []
        for event in events where !event.isSaved && (event.eventEnd ?? event.eventStart ?? now) < eventCutoff {
            modelContext.delete(event)
        }
    }
}
