import Foundation
import SwiftData
import UserNotifications

/// Local notifications before bookmarked events start. `sync` rebuilds the whole set from the store, so
/// saving, unsaving, rescheduling and cancelling all go through the same path.
@MainActor
enum EventReminders {
    static let prefix = "reminder|"
    /// iOS keeps at most 64 pending notifications per app. The rest are added as earlier ones fire.
    static let limit = 60

    static func sync(container: ModelContainer, lead: TimeInterval) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) }
        // No suspension from here on, so overlapping syncs can't restore a reminder that was just removed.
        // A fresh context sees what the background writer committed.
        let descriptor = FetchDescriptor<Article>(predicate: #Predicate { $0.isSaved && $0.eventStart != nil })
        guard let saved = try? ModelContext(container).fetch(descriptor) else { return }
        let wanted = requests(for: saved, lead: lead)
        center.removePendingNotificationRequests(
            withIdentifiers: Array(Set(pending).subtracting(wanted.map(\.identifier))))
        wanted.forEach(add)
    }

    /// Not async, so `sync` can add every reminder without suspending.
    private static func add(_ request: UNNotificationRequest) {
        UNUserNotificationCenter.current().add(request) { error in
            if let error { print("Could not schedule reminder: \(error)") }
        }
    }

    static func requests(for events: [Article], lead: TimeInterval, now: Date = .now) -> [UNNotificationRequest] {
        events.compactMap { event in fireDate(for: event, lead: lead, now: now).map { (event, $0) } }
            .sorted { ($0.1, $0.0.id) < ($1.1, $1.0.id) }
            .prefix(limit)
            .map { event, date in
                let content = UNMutableNotificationContent()
                content.title = event.listTitle
                content.body = String(localized: "Starts \(event.eventDetails)")
                content.sound = .default
                content.threadIdentifier = "umd-saved"
                content.userInfo = [Notifier.articleIDKey: event.id]
                // An absolute time: campus events don't move when the phone changes time zone.
                var calendar = Calendar(identifier: .gregorian)
                calendar.timeZone = .gmt
                var parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
                parts.calendar = calendar
                parts.timeZone = .gmt
                return UNNotificationRequest(
                    identifier: prefix + event.id, content: content,
                    trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))
            }
    }

    /// Nil when there's nothing to remind about, including when the reminder time has already
    /// passed or the start time isn't known yet.
    static func fireDate(for event: Article, lead: TimeInterval, now: Date = .now) -> Date? {
        guard lead > 0, event.isSaved, !event.isCancelled, !event.isAllDay, let start = event.eventStart else { return nil }
        let date = start.addingTimeInterval(-lead)
        return date > now ? date : nil
    }
}
