import SwiftData
import SwiftUI

struct FeedListView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(CalendarAccess.self) private var calendar
    @Query private var articles: [Article]
    private let category: FeedCategory?
    private let globalSearch: Bool
    @State private var searchText = ""
    @State private var filters = FeedFilters()

    @State private var now = Date()

    private var visibleArticles: [Article] {
        let matching = articles.filter { article in
            (globalSearch || filters.savedOnly || category != nil || settings.interests.contains(article.category))
                && filters.matches(article, searchText: searchText, now: now, schedule: calendar.schedule,
                                   disabledSourceIDs: settings.disabledSourceIDs)
        }
        guard category == nil else { return matching }
        // Mixed lists: what's closest to now first, whether it's a story or an event.
        return matching.sorted { ($0.distance(from: now), $0.id) < ($1.distance(from: now), $1.id) }
    }

    private var sources: [String] {
        Array(Set(articles.filter { $0.isSaved || settings.isEnabled(id: $0.sourceID) }.map(\.sourceName))).sorted()
    }

    init(category: FeedCategory?, globalSearch: Bool = false) {
        self.category = category
        self.globalSearch = globalSearch
        let eventsRaw = FeedCategory.events.rawValue
        switch category {
        case .some(.events):
            _articles = Query(filter: #Predicate<Article> { $0.categoryRaw == eventsRaw },
                              sort: [SortDescriptor(\Article.eventStart)])
        case .some(let category):
            let raw = category.rawValue
            _articles = Query(filter: #Predicate<Article> { $0.categoryRaw == raw },
                              sort: [SortDescriptor(\Article.published, order: .reverse)])
        case .none:
            _articles = Query(sort: [SortDescriptor(\Article.published, order: .reverse)])
        }
    }

    var body: some View {
        let visible = visibleArticles
        // The first story gets a large picture, like a front page. Search results stay compact.
        let leadID = globalSearch || !searchText.isEmpty ? nil : visible.first?.id
        List {
            if category == .events {
                eventFilters
            } else if !Summarizer.isAvailable {
                Section { AIStatusBanner(status: Summarizer.status) }
            }
            ForEach(visible) { article in
                NavigationLink(value: article.id) {
                    ArticleRow(article: article, isLead: article.id == leadID)
                }
                .swipeActions(edge: .leading) {
                    Button(article.isSaved ? "Remove Bookmark" : "Save", systemImage: article.isSaved ? "bookmark.slash" : "bookmark") {
                        environment.toggleSaved(article)
                    }
                    .tint(.indigo)
                }
            }
        }
        .listStyle(.plain)
        .task {
            while !Task.isCancelled {
                now = .now
                try? await Task.sleep(for: .seconds(60))
            }
        }
        .onChange(of: calendar.schedule == nil) { _, missing in
            if missing { filters.fitsSchedule = false }
        }
        .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: globalSearch ? "Search all content" : "Search this section")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Menu {
                    Toggle("Saved Only", systemImage: "bookmark", isOn: $filters.savedOnly)
                    Picker("Source", selection: $filters.source) {
                        Text("All Sources").tag("")
                        ForEach(sources, id: \.self) { Text($0).tag($0) }
                    }
                    Picker("Reading Status", selection: $filters.readState) {
                        Text("All Stories").tag(FeedFilters.ReadState.all)
                        Text("Unread").tag(FeedFilters.ReadState.unread)
                        Text("Read").tag(FeedFilters.ReadState.read)
                    }
                    Picker("Time Range", selection: $filters.period) {
                        Text("Any Time").tag(FeedFilters.Period.any)
                        if category == .events || globalSearch {
                            Text("Today").tag(FeedFilters.Period.today)
                            Text("Tomorrow").tag(FeedFilters.Period.tomorrow)
                            Text("This Weekend").tag(FeedFilters.Period.weekend)
                        }
                        Text("Past 7 Days").tag(FeedFilters.Period.week)
                        Text("Past 30 Days").tag(FeedFilters.Period.month)
                        Text("Upcoming Events").tag(FeedFilters.Period.upcoming)
                    }
                    if globalSearch {
                        Picker("Category", selection: $filters.category) {
                            Text("All").tag("")
                            ForEach(FeedCategory.allCases) { Text($0.title).tag($0.rawValue) }
                        }
                    }
                    Button("Reset Filters") { filters = FeedFilters() }
                } label: {
                    Label("Filters", systemImage: filters.isActive
                          ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                }
            }
        }
        .overlay {
            Group {
                if visible.isEmpty {
                    if environment.isRefreshing && articles.isEmpty {
                        ProgressView("Loading…")
                    } else if !searchText.isEmpty || filters.isActive {
                        ContentUnavailableView("No Results", systemImage: "magnifyingglass",
                                               description: Text("Try another keyword or reset the filters."))
                    } else {
                        ContentUnavailableView(category == .events ? "No Upcoming Events" : "No Stories Yet",
                                               systemImage: category == .events ? "calendar" : "newspaper",
                                               description: Text("Pull down to refresh."))
                    }
                }
            }
            .allowsHitTesting(false)
        }
    }

    private var eventFilters: some View {
        ScrollView(.horizontal) {
            HStack {
                Toggle("Free Food", systemImage: "fork.knife", isOn: $filters.freeFoodOnly)
                if calendar.schedule != nil {
                    Toggle("Fits My Schedule", systemImage: "calendar.badge.checkmark", isOn: $filters.fitsSchedule)
                } else {
                    Button("Fits My Schedule", systemImage: "calendar.badge.clock") {
                        Task {
                            await calendar.enable()
                            filters.fitsSchedule = calendar.schedule != nil
                        }
                    }
                    .disabled(calendar.requesting)
                }
                Toggle("Saved Only", systemImage: "bookmark", isOn: $filters.savedOnly)
            }
            .font(.subheadline.weight(.medium))
            .toggleStyle(.button)
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
        }
        .scrollIndicators(.hidden)
        .listRowSeparator(.hidden)
    }
}

struct AIStatusBanner: View {
    let status: AIStatus

    var body: some View {
        Label {
            Text(status.message)
        } icon: {
            Image(systemName: status.isAvailable ? "sparkles" : "exclamationmark.triangle")
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }
}

struct ArticleRow: View {
    @Environment(CalendarAccess.self) private var calendar
    @Environment(\.dynamicTypeSize) private var typeSize
    let article: Article
    var isLead = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if isLead, let url = article.imageURL {
                StoryImage(url: url, style: .lead).padding(.bottom, 4)
            }
            HStack(spacing: 6) {
                if !article.isRead {
                    Circle().fill(.tint).frame(width: 8, height: 8)
                }
                Text(article.sourceName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if article.isSaved {
                    Image(systemName: "bookmark.fill").foregroundStyle(.tint).accessibilityLabel("Saved")
                }
                if article.hasAISummary {
                    Image(systemName: "sparkles")
                        .font(.caption)
                        .foregroundStyle(.purple)
                        .accessibilityLabel("AI summary")
                }
                if article.category != .events, !article.dateIsEstimated {
                    Text(article.published, format: .relative(presentation: .named))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 6) { details }
                    .frame(maxWidth: .infinity, alignment: .leading)
                // The largest text sizes need the whole width.
                if !isLead, !typeSize.isAccessibilitySize, let url = article.imageURL {
                    StoryImage(url: url, style: .thumbnail)
                }
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder private var details: some View {
        Text(article.listTitle)
            .font(.headline)
            .lineLimit(3)
        if let start = article.eventStart {
            if article.isCancelled {
                Label("Event Cancelled", systemImage: "calendar.badge.minus").foregroundStyle(.red)
            } else if article.hasFreeFood {
                Label("Free Food", systemImage: "fork.knife").font(.caption.bold()).foregroundStyle(.green)
            }
            if !article.isCancelled {
                if !article.isAllDay, start <= .now, EventPlanning.end(start: start, end: article.eventEnd) > .now {
                    Label("In Progress", systemImage: "clock").font(.caption.bold()).foregroundStyle(.tint)
                }
                ScheduleLabel(status: article.scheduleStatus(in: calendar.schedule)).lineLimit(1)
            }
            Label {
                Text(start, format: article.eventTimeFormat)
            } icon: {
                Image(systemName: "calendar")
            }
            .font(.subheadline)
            if let location = article.location {
                Label(location, systemImage: "mappin.and.ellipse")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        let summary = article.displaySummary
        if !summary.isEmpty {
            Text(summary)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(3)
        }
    }
}
