import AppIntents

/// Phrases Siri knows as soon as the app is installed. Each needs the app's name.
/// Translations are in AppShortcuts.xcstrings, one entry per shortcut, keyed by its first phrase.
struct CampusShortcuts: AppShortcutsProvider {
    static let shortcutTileColor: ShortcutTileColor = .red

    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CampusEventsIntent(),
            phrases: [
                "What's happening \(\.$day) in \(.applicationName)",
                "Show events for \(\.$day) in \(.applicationName)",
                "What's happening on campus in \(.applicationName)",
            ],
            shortTitle: "Campus Events", systemImageName: "calendar")
        AppShortcut(
            intent: FreeFoodIntent(),
            phrases: [
                "Find free food in \(.applicationName)",
                "Is there free food in \(.applicationName)",
            ],
            shortTitle: "Free Food", systemImageName: "fork.knife")
        AppShortcut(
            intent: CampusNewsIntent(),
            phrases: [
                "What's the news in \(.applicationName)",
                "Read campus news in \(.applicationName)",
            ],
            shortTitle: "Campus News", systemImageName: "newspaper")
        AppShortcut(
            intent: NextClassIntent(),
            phrases: [
                "What's my next class in \(.applicationName)",
                "Where is my next class in \(.applicationName)",
            ],
            shortTitle: "Next Class", systemImageName: "backpack")
        AppShortcut(
            intent: FinalExamsIntent(),
            phrases: [
                "When are my finals in \(.applicationName)",
                "When is my next final in \(.applicationName)",
            ],
            shortTitle: "Final Exams", systemImageName: "pencil.and.list.clipboard")
        AppShortcut(
            intent: ShowBuildingIntent(),
            phrases: [
                "Show \(\.$building) in \(.applicationName)",
                "Where is \(\.$building) in \(.applicationName)",
                "Find a building in \(.applicationName)",
            ],
            shortTitle: "Find Building", systemImageName: "map")
    }
}
