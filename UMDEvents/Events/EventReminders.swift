import Foundation
import SwiftData
import UserNotifications

/// Local notifications before bookmarked events and final exams start. `sync` rebuilds the whole set from the store, so
/// saving, unsaving, rescheduling and cancelling all go through the same path.
@MainActor
enum EventReminders {
    static let prefix = "reminder|"
    /// iOS keeps at most 64 pending notifications per app. The rest are added as earlier ones fire.
    static let limit = 60

    static func sync(container: ModelContainer, lead: TimeInterval, exams: [FinalExam], examLead: TimeInterval) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) }
        // No suspension from here on, so overlapping syncs can't restore a reminder that was just removed.
        // A fresh context sees what the background writer committed.
        let descriptor = FetchDescriptor<Article>(predicate: #Predicate { $0.isSaved && $0.eventStart != nil })
        guard let saved = try? ModelContext(container).fetch(descriptor) else { return }
        let wanted = requests(for: saved, lead: lead, exams: exams, examLead: examLead)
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

    static func requests(
        for events: [Article], lead: TimeInterval, exams: [FinalExam] = [], examLead: TimeInterval = 0, now: Date = .now
    ) -> [UNNotificationRequest] {
        let saved = events.compactMap { event in fireDate(for: event, lead: lead, now: now).map { date in
            let content = UNMutableNotificationContent()
            content.title = event.listTitle
            content.body = String(localized: "Starts \(event.eventDetails)")
            content.threadIdentifier = "umd-saved"
            content.userInfo = [Notifier.articleIDKey: event.id]
            return request(prefix + event.id, content, at: date)
        } }
        return (saved + requests(for: exams, lead: examLead, now: now))
            .sorted { ($0.date, $0.request.identifier) < ($1.date, $1.request.identifier) }
            .prefix(limit)
            .map(\.request)
    }

    /// One reminder at the chosen time and one an hour before.
    private static func requests(for exams: [FinalExam], lead: TimeInterval, now: Date) -> [(date: Date, request: UNNotificationRequest)] {
        guard lead > 0 else { return [] }
        return exams.flatMap { exam in
            [lead, 3600].compactMap { before in
                let date = exam.start.addingTimeInterval(-before)
                guard date > now else { return nil }
                let time = exam.start.formatted(.dateTime.weekday(.wide).month().day().hour().minute().onCampus)
                let content = UNMutableNotificationContent()
                content.title = exam.title
                content.body = String(localized: "\(time). Check Testudo for the room and any changes.")
                content.threadIdentifier = "umd-exams"
                return request("\(prefix)exam|\(exam.id)|\(Int(before))", content, at: date)
            }
        }
    }

    private static func request(
        _ id: String, _ content: UNMutableNotificationContent, at date: Date
    ) -> (date: Date, request: UNNotificationRequest) {
        content.sound = .default
        // An absolute time: campus events don't move when the phone changes time zone.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        var parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        parts.calendar = calendar
        parts.timeZone = .gmt
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        return (date, UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    /// Nil when there's nothing to remind about, including when the reminder time has already
    /// passed or the start time isn't known yet.
    static func fireDate(for event: Article, lead: TimeInterval, now: Date = .now) -> Date? {
        guard lead > 0, event.isSaved, !event.isCancelled, !event.isAllDay, let start = event.eventStart else { return nil }
        let date = start.addingTimeInterval(-lead)
        return date > now ? date : nil
    }
}
