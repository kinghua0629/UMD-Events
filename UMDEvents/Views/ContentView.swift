import EventKit
import SwiftUI

enum AppTab: Hashable {
    case all
    case search
    case category(FeedCategory)
    case more

    /// iPhone fits five tabs. A sixth makes the system wrap the extra ones in its own navigation
    /// controller, which adds a second navigation bar, so these live in our own More tab.
    static let moreCategories: [FeedCategory] = [.sports, .department]

    static func containing(_ category: FeedCategory) -> AppTab {
        moreCategories.contains(category) ? .more : .category(category)
    }
}

struct ContentView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(\.scenePhase) private var scenePhase
    @State private var calendar = CalendarAccess()
    @State private var selection: AppTab = .all
    /// Each tab keeps its own navigation stack.
    @State private var paths: [AppTab: NavigationPath] = [:]
    @State private var showSettings = false

    var body: some View {
        TabView(selection: $selection) {
            Tab("All", systemImage: "square.stack", value: AppTab.all) {
                feed(.all)
            }
            Tab(value: AppTab.category(.news)) {
                feed(.category(.news))
            } label: {
                Label { Text(FeedCategory.news.title) } icon: { Image(systemName: FeedCategory.news.symbol) }
            }
            // Use a regular tab: the search role pins its placement to the system's trailing position.
            Tab("Search", systemImage: "magnifyingglass", value: AppTab.search) {
                feed(.search)
            }
            Tab(value: AppTab.category(.events)) {
                feed(.category(.events))
            } label: {
                Label { Text(FeedCategory.events.title) } icon: { Image(systemName: FeedCategory.events.symbol) }
            }
            Tab("More", systemImage: "ellipsis", value: AppTab.more) {
                more
            }
        }
        .environment(calendar)
        .onOpenURL { url in
            if let id = CampusSnapshot.articleID(from: url) { environment.pendingArticleID = id }
        }
        .onChange(of: settings.disabledSourceIDs) { _, _ in
            WidgetPublisher.publish(container: environment.container, sources: settings.enabledSources)
        }
        .onChange(of: settings.classes) { _, _ in calendar.reload() }
        .alert("Calendar Access", isPresented: $calendar.showPermissionHelp) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Allow full calendar access to check for conflicts on this iPhone. You can still add events without it.")
        }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
            if calendar.schedule != nil { calendar.reload() }
        }
        .fullScreenCover(isPresented: Binding(
            get: { !settings.hasCompletedWelcome },
            set: { _ in }
        )) { WelcomeView() }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .task {
            calendar.reload()
            #if DEBUG
            let arguments = ProcessInfo.processInfo.arguments
            let skipPrompt = arguments.contains("-skipNotificationPrompt")
            // `-openArticle <id>` opens a story on launch (for screenshots/manual testing).
            if let i = arguments.firstIndex(of: "-openArticle"), i + 1 < arguments.count {
                environment.pendingArticleID = arguments[i + 1]
            }
            #else
            let skipPrompt = false
            #endif
            if !skipPrompt && settings.hasCompletedWelcome { await Notifier.requestAuthorization() }
            if environment.isStale { await environment.refresh(summarizeLimit: 10) }
        }
        .onChange(of: settings.hasCompletedWelcome) { _, completed in
            guard completed else { return }
            Task {
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("-skipNotificationPrompt") { return }
                #endif
                await Notifier.requestAuthorization()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            calendar.reload()
            guard environment.isStale else { return }
            Task { await environment.refresh(summarizeLimit: 10) }
        }
        .onChange(of: environment.pendingArticleID, initial: true) { _, id in
            guard let id else { return }
            openFromNotification(id)
            environment.pendingArticleID = nil
        }
        .onChange(of: environment.pendingBuildingID, initial: true) { _, id in
            guard let id else { return }
            showSettings = false
            var path = NavigationPath()
            path.append(CampusMapRoute(buildingID: id))
            selection = .more
            paths[.more] = path
            environment.pendingBuildingID = nil
        }
    }

    private func feed(_ tab: AppTab) -> some View {
        NavigationStack(path: pathBinding(tab)) {
            list(tab)
                .navigationDestination(for: String.self) { id in
                    ArticleDetailView(articleID: id)
                }
                .navigationDestination(for: CampusMapRoute.self) { CampusMapView(route: $0).id($0) }
        }
    }

    private var more: some View {
        NavigationStack(path: pathBinding(.more)) {
            List {
                ForEach(AppTab.moreCategories) { category in
                    NavigationLink(value: category) {
                        Label { Text(category.title) } icon: { Image(systemName: category.symbol) }
                    }
                }
                NavigationLink(value: CampusMapRoute()) { Label("Campus Map", systemImage: "map") }
            }
            .navigationTitle("More")
            .toolbar { settingsButton }
            .navigationDestination(for: FeedCategory.self) { list(.category($0)) }
            .navigationDestination(for: CampusMapRoute.self) { CampusMapView(route: $0).id($0) }
            .navigationDestination(for: String.self) { id in
                ArticleDetailView(articleID: id)
            }
        }
    }

    private func list(_ tab: AppTab) -> some View {
        FeedListView(category: category(of: tab), globalSearch: tab == .search)
            .navigationTitle(title(of: tab))
            .toolbar { settingsButton }
            .refreshable { await environment.refresh(summarizeLimit: 10) }
    }

    private var settingsButton: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button("Settings", systemImage: "gearshape") { showSettings = true }
        }
    }

    private func category(of tab: AppTab) -> FeedCategory? {
        if case .category(let category) = tab { return category }
        return nil
    }

    private func title(of tab: AppTab) -> Text {
        switch tab {
        case .all: Text("UMD Events")
        case .search: Text("Search")
        case .more: Text("More")
        case .category(let category): Text(category.title)
        }
    }

    private func pathBinding(_ tab: AppTab) -> Binding<NavigationPath> {
        Binding { paths[tab] ?? NavigationPath() } set: { paths[tab] = $0 }
    }

    /// Opens the article in its category's tab (article IDs are "sourceID|guid").
    private func openFromNotification(_ id: String) {
        let sourceID = String(id.prefix { $0 != "|" })
        let category = settings.allSources.first { $0.id == sourceID }?.category
        let tab = category.map(AppTab.containing) ?? .all
        var path = NavigationPath()
        if tab == .more, let category { path.append(category) }
        path.append(id)
        selection = tab
        paths[tab] = path
    }
}
