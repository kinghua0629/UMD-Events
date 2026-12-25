import Foundation
import UserNotifications

struct NotificationItem: Sendable {
    var id: String
    var title: String
    var body: String
    var source: String
}

enum Notifier {
    static let articleIDKey = "articleID"

    @discardableResult
    static func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /// Posts one notification per refresh: the story itself if there's one, a digest otherwise.
    static func post(_ items: [NotificationItem]) async {
        guard let first = items.first else { return }
        let content = UNMutableNotificationContent()
        content.threadIdentifier = "umd-news"
        content.sound = .default
        if items.count == 1 {
            content.title = first.title
            content.subtitle = first.source
            content.body = String(first.body.prefix(240))
            content.userInfo = [articleIDKey: first.id]
        } else {
            content.title = String(localized: "\(items.count) new updates")
            content.body = items.prefix(3).map { "• \($0.title)" }.joined(separator: "\n")
        }
        await add(content)
    }

    /// Changes to bookmarked events. Each gets its own notification, and a later change replaces an earlier one.
    static func postChanges(_ items: [NotificationItem]) async {
        await postEach(items, thread: "umd-saved", prefix: "change|")
    }

    static func postAlerts(_ items: [NotificationItem]) async {
        await postEach(items, thread: "umd-alerts", prefix: "alert|")
    }

    private static func postEach(_ items: [NotificationItem], thread: String, prefix: String) async {
        for item in items {
            let content = UNMutableNotificationContent()
            content.threadIdentifier = thread
            content.sound = .default
            content.title = item.title
            content.subtitle = item.source
            content.body = String(item.body.prefix(240))
            content.userInfo = [articleIDKey: item.id]
            await add(content, identifier: prefix + item.id)
        }
    }

    static func sendTest() async {
        await requestAuthorization()
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Test notification")
        content.body = String(localized: "Notifications are working.")
        content.sound = .default
        await add(content)
    }

    private static func add(_ content: UNNotificationContent, identifier: String = UUID().uuidString) async {
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        try? await UNUserNotificationCenter.current().add(request)
    }
}
