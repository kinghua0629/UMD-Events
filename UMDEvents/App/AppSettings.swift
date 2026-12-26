import Foundation
import Observation

@Observable @MainActor
final class AppSettings {
    static let shared = AppSettings()

    private enum Keys {
        static let disabled = "disabledSourceIDs"
        static let custom = "customSources"
        static let notify = "notifyCategories"
        static let interval = "refreshInterval"
        static let known = "knownSourceIDs"
        static let reminder = "eventReminderLead"
        static let examReminder = "examReminderLead"
        static let changes = "notifySavedChanges"
        static let alerts = "notifySafetyAlerts"
        static let classes = "classSections"
    }

    var hasCompletedWelcome: Bool {
        didSet { defaults.set(hasCompletedWelcome, forKey: "hasCompletedWelcome") }
    }

    var interests: Set<FeedCategory> {
        didSet { defaults.set(interests.map(\.rawValue), forKey: "interests") }
    }

    private let defaults: UserDefaults

    var disabledSourceIDs: Set<String> {
        didSet { defaults.set(Array(disabledSourceIDs), forKey: Keys.disabled) }
    }

    var customSources: [FeedSource] {
        didSet { defaults.set(try? JSONEncoder().encode(customSources), forKey: Keys.custom) }
    }

    var notifyCategories: Set<FeedCategory> {
        didSet { defaults.set(notifyCategories.map(\.rawValue), forKey: Keys.notify) }
    }

    var refreshInterval: TimeInterval {
        didSet { defaults.set(refreshInterval, forKey: Keys.interval) }
    }

    /// Seconds before a bookmarked event starts; 0 turns reminders off.
    var eventReminderLead: TimeInterval {
        didSet { defaults.set(eventReminderLead, forKey: Keys.reminder) }
    }

    /// Seconds before a final exam, on top of the reminder an hour before; 0 turns both off.
    var examReminderLead: TimeInterval {
        didSet { defaults.set(examReminderLead, forKey: Keys.examReminder) }
    }

    /// Notify when a bookmarked event is moved or cancelled.
    var notifySavedChanges: Bool {
        didSet { defaults.set(notifySavedChanges, forKey: Keys.changes) }
    }

    var notifySafetyAlerts: Bool {
        didSet { defaults.set(notifySafetyAlerts, forKey: Keys.alerts) }
    }

    /// The user's class sections. Kept on the device.
    var classes: [ClassSection] {
        didSet { defaults.set(try? JSONEncoder().encode(classes), forKey: Keys.classes) }
    }

    /// Sources fetched successfully at least once (their backlog is never notified).
    var knownSourceIDs: Set<String> {
        didSet { defaults.set(Array(knownSourceIDs), forKey: Keys.known) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        hasCompletedWelcome = defaults.bool(forKey: "hasCompletedWelcome")
        interests = defaults.stringArray(forKey: "interests")
            .map { Set($0.compactMap(FeedCategory.init(rawValue:))) } ?? Set(FeedCategory.allCases)
        disabledSourceIDs = Set(defaults.stringArray(forKey: Keys.disabled) ?? [])
        customSources = defaults.data(forKey: Keys.custom)
            .flatMap { try? JSONDecoder().decode([FeedSource].self, from: $0) } ?? []
        notifyCategories = defaults.stringArray(forKey: Keys.notify)
            .map { Set($0.compactMap(FeedCategory.init(rawValue:))) } ?? [.news, .sports, .department]
        let interval = defaults.double(forKey: Keys.interval)
        refreshInterval = interval > 0 ? interval : 3600
        eventReminderLead = defaults.object(forKey: Keys.reminder) == nil ? 1800 : defaults.double(forKey: Keys.reminder)
        examReminderLead = defaults.object(forKey: Keys.examReminder) == nil
            ? ExamReminderLead.day.rawValue : defaults.double(forKey: Keys.examReminder)
        notifySavedChanges = defaults.object(forKey: Keys.changes) == nil || defaults.bool(forKey: Keys.changes)
        notifySafetyAlerts = defaults.object(forKey: Keys.alerts) == nil || defaults.bool(forKey: Keys.alerts)
        classes = defaults.data(forKey: Keys.classes)
            .flatMap { try? JSONDecoder().decode([ClassSection].self, from: $0) } ?? []
        knownSourceIDs = Set(defaults.stringArray(forKey: Keys.known) ?? [])
    }

    var allSources: [FeedSource] { DefaultSources.all + customSources }
    var enabledSources: [FeedSource] { allSources.filter { !disabledSourceIDs.contains($0.id) } }

    func isEnabled(_ source: FeedSource) -> Bool { isEnabled(id: source.id) }
    func isEnabled(id: String) -> Bool { !disabledSourceIDs.contains(id) }

    /// Adds a section, replacing another section of the same course.
    func addClass(_ section: ClassSection) {
        classes = (classes.filter { $0.course != section.course || $0.term != section.term } + [section])
            .sorted { $0.id < $1.id }
    }

    func setEnabled(_ source: FeedSource, _ enabled: Bool) {
        if enabled {
            disabledSourceIDs.remove(source.id)
        } else {
            disabledSourceIDs.insert(source.id)
            // Turning it back on later starts over, without notifying for what was missed.
            knownSourceIDs.remove(source.id)
        }
    }
}
