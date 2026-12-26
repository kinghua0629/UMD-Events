import EventKit
import EventKitUI
import SwiftUI

@Observable @MainActor
final class CalendarAccess {
    private let store = EKEventStore()
    /// Calendar entries and class meetings. Nil when there's neither calendar access nor any class.
    private(set) var schedule: Schedule?
    private(set) var hasCalendarAccess = EKEventStore.authorizationStatus(for: .event) == .fullAccess
    private(set) var requesting = false
    var showPermissionHelp = false

    func enable() async {
        guard !requesting else { return }
        requesting = true
        defer { requesting = false }
        if EKEventStore.authorizationStatus(for: .event) != .fullAccess {
            _ = try? await store.requestFullAccessToEvents()
        }
        reload()
        showPermissionHelp = !hasCalendarAccess
    }

    func reload() {
        hasCalendarAccess = EKEventStore.authorizationStatus(for: .event) == .fullAccess
        let classes = AppSettings.shared.classes
        guard hasCalendarAccess || !classes.isEmpty else {
            schedule = nil
            return
        }
        let now = Date()
        let window = now.addingTimeInterval(-86400)..<now.addingTimeInterval(EventPlanning.horizon + 86400)
        var blocks = Schedule.classBlocks(classes, in: window)
        blocks += FinalExam.all(for: classes).filter { window.contains($0.start) }
            .map { Schedule.Block(start: $0.start, end: $0.end, title: $0.title, url: nil) }
        if hasCalendarAccess {
            let query = store.predicateForEvents(withStart: window.lowerBound, end: window.upperBound, calendars: nil)
            blocks += store.events(matching: query).compactMap(Self.block)
        }
        schedule = Schedule(window: window, blocks: blocks)
    }

    /// Holidays, birthdays and deadlines are all-day entries. They don't occupy the day.
    static func block(for event: EKEvent) -> Schedule.Block? {
        guard !event.isAllDay, event.status != .canceled, event.availability != .free,
            event.attendees?.contains(where: { $0.isCurrentUser && $0.participantStatus == .declined }) != true,
            let start = event.startDate, let end = event.endDate, end > start
        else { return nil }
        return Schedule.Block(
            start: start, end: end, title: event.title ?? String(localized: "Busy"), url: event.url)
    }
}

// EventKitUI presents the user's own save/cancel sheet even without read access.
struct CalendarEditor: UIViewControllerRepresentable {
    let article: Article
    let start: Date
    let reminder: TimeInterval?
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator { Coordinator(dismiss: dismiss) }

    func makeUIViewController(context: Context) -> EKEventEditViewController {
        let store = EKEventStore()
        let event = EKEvent(eventStore: store)
        event.title = article.title
        event.startDate = start
        // The last second of an all-day event's final day; midnight would count as one more day.
        event.endDate = EventPlanning.end(start: start, end: article.eventEnd).addingTimeInterval(article.isAllDay ? -1 : 0)
        event.isAllDay = article.isAllDay
        event.location = article.location
        event.url = article.link
        event.notes = article.rawSummary
        if let reminder { event.addAlarm(EKAlarm(relativeOffset: -reminder)) }
        let editor = EKEventEditViewController()
        editor.eventStore = store
        editor.event = event
        editor.editViewDelegate = context.coordinator
        return editor
    }

    func updateUIViewController(_ editor: EKEventEditViewController, context: Context) {}

    final class Coordinator: NSObject, EKEventEditViewDelegate {
        let dismiss: DismissAction
        init(dismiss: DismissAction) { self.dismiss = dismiss }

        func eventEditViewController(
            _ controller: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction
        ) {
            dismiss()
        }
    }
}
