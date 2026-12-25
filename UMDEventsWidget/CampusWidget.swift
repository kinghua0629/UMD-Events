import SwiftUI
import WidgetKit

struct AgendaEntry: TimelineEntry {
    let date: Date
    let event: CampusSnapshot.Event?
    let news: CampusSnapshot.Story?
}

struct AgendaProvider: TimelineProvider {
    func placeholder(in context: Context) -> AgendaEntry {
        AgendaEntry(
            date: .now,
            event: .init(
                story: .init(id: "sample", title: "Student Organization Fair"),
                start: .now.addingTimeInterval(3600), location: "STAMP", freeFood: true),
            news: .init(id: "sample", title: "Campus news"))
    }

    private func snapshot() -> CampusSnapshot {
        guard let file = CampusSnapshot.file, let data = try? Data(contentsOf: file),
            let value = try? JSONDecoder().decode(CampusSnapshot.self, from: data)
        else {
            return CampusSnapshot(events: [], news: nil)
        }
        return value
    }

    func getSnapshot(in context: Context, completion: @escaping (AgendaEntry) -> Void) {
        if context.isPreview { return completion(placeholder(in: context)) }
        let value = snapshot()
        let now = Date()
        completion(AgendaEntry(date: now, event: value.next(at: now), news: value.news))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AgendaEntry>) -> Void) {
        let value = snapshot()
        let entries = value.changes(from: .now).map {
            AgendaEntry(date: $0, event: value.next(at: $0), news: value.news)
        }
        completion(Timeline(entries: entries, policy: .never))
    }
}

struct CampusWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: AgendaEntry

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                if let event = entry.event {
                    HStack {
                        Text(event.start, format: event.timeFormat(at: entry.date))
                            .foregroundStyle(.red)
                            .widgetAccentable()
                        if event.freeFood {
                            Image(systemName: "fork.knife").accessibilityLabel("Free Food")
                        }
                    }
                    .font(.caption.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    Text(event.story.title).font(.headline).lineLimit(family == .accessoryRectangular ? 2 : 3)
                    if let location = event.location, family != .accessoryRectangular {
                        Label(location, systemImage: "mappin").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                } else if let news = entry.news {
                    headline(news)
                } else {
                    Text("UMD Events").font(.headline)
                    Text("Open the app to refresh campus updates.").font(.caption)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if family == .systemMedium, entry.event != nil, let news = entry.news, let url = news.url {
                Divider()
                Link(destination: url) {
                    VStack(alignment: .leading, spacing: 6) { headline(news) }
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .widgetURL(entry.event?.story.url ?? entry.news?.url)
        .containerBackground(.background, for: .widget)
    }

    @ViewBuilder
    private func headline(_ news: CampusSnapshot.Story) -> some View {
        Label("Campus News", systemImage: "newspaper").font(.caption.bold()).foregroundStyle(.secondary)
        Text(news.title).font(.subheadline.weight(.semibold)).lineLimit(family == .accessoryRectangular ? 2 : 4)
    }
}

@main
struct CampusWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: CampusSnapshot.kind, provider: AgendaProvider()) {
            CampusWidgetView(entry: $0)
        }
        .configurationDisplayName("UMD Events")
        .description("See the next campus event and the latest news.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}
