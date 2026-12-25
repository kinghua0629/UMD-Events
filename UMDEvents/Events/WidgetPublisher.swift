import Foundation
import SwiftData
import WidgetKit

@MainActor
enum WidgetPublisher {
    static func publish(container: ModelContainer, sources: [FeedSource], now: Date = .now) {
        guard let file = CampusSnapshot.file else { return }
        guard let snapshot = try? snapshot(container: container, sources: sources, now: now) else { return }
        if let data = try? Data(contentsOf: file),
            (try? JSONDecoder().decode(CampusSnapshot.self, from: data)) == snapshot
        {
            return
        }
        do {
            try JSONEncoder().encode(snapshot).write(to: file, options: .atomic)
            WidgetCenter.shared.reloadTimelines(ofKind: CampusSnapshot.kind)
        } catch {
            print("Could not update widget snapshot: \(error)")
        }
    }

    static func snapshot(container: ModelContainer, sources: [FeedSource], now: Date) throws -> CampusSnapshot {
        let enabled = Set(sources.filter { !$0.isCustom }.map(\.id))
        // Use a fresh context after the background writer commits. Only public feed data crosses the app boundary.
        let context = ModelContext(container)
        let descriptor = FetchDescriptor<Article>(sortBy: [SortDescriptor(\.published, order: .reverse)])
        let articles = try context.fetch(descriptor)
        let visible = articles.filter { enabled.contains($0.sourceID) }
        let events = visible.compactMap { article -> CampusSnapshot.Event? in
            guard !article.isCancelled, let start = article.eventStart, start > now else { return nil }
            return .init(
                story: .init(id: article.id, title: article.listTitle), start: start,
                location: article.location, freeFood: article.hasFreeFood,
                allDay: article.isAllDay ? true : nil)
        }.sorted { ($0.start, $0.story.id) < ($1.start, $1.story.id) }.prefix(150)  // one timeline entry each
        let news = visible.first { $0.category == .news }.map { CampusSnapshot.Story(id: $0.id, title: $0.listTitle) }
        return CampusSnapshot(events: Array(events), news: news)
    }
}
