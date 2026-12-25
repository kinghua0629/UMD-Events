import SwiftUI

struct ScheduleLabel: View {
    let status: Schedule.Status

    var body: some View {
        Group {
            switch status {
            case .available:
                Label("Available", systemImage: "checkmark.circle").foregroundStyle(.green)
            case .conflict(let title):
                Label("Conflicts with \(title)", systemImage: "calendar.badge.exclamationmark").foregroundStyle(.red)
            case .shortBreak(let minutes):
                Label("\(minutes) min between events", systemImage: "clock").foregroundStyle(.orange)
            case .alreadyAdded:
                Label("On your calendar", systemImage: "calendar.badge.checkmark")
            case .unknown:
                EmptyView()
            }
        }
        .font(.subheadline)
    }
}

enum ReminderLead: TimeInterval, CaseIterable, Identifiable {
    case off = 0
    case quarterHour = 900
    case halfHour = 1800
    case hour = 3600
    case day = 86400

    var id: TimeInterval { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .off: "Off"
        case .quarterHour: "15 minutes before"
        case .halfHour: "30 minutes before"
        case .hour: "1 hour before"
        case .day: "1 day before"
        }
    }
}

struct EventActions: View {
    @Environment(CalendarAccess.self) private var calendar
    @Environment(AppSettings.self) private var settings
    let article: Article
    let start: Date
    @State private var showEditor = false
    @State private var reminder: TimeInterval?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if article.hasFreeFood {
                Label("Free Food", systemImage: "fork.knife").foregroundStyle(.green)
            }
            if EventReminders.fireDate(for: article, lead: settings.eventReminderLead) != nil,
                let lead = ReminderLead(rawValue: settings.eventReminderLead)
            {
                Label("Reminder: \(String(localized: lead.title))", systemImage: "bell")
                    .foregroundStyle(.secondary)
            }
            if calendar.schedule != nil {
                ScheduleLabel(status: article.scheduleStatus(in: calendar.schedule))
            }
            if !calendar.hasCalendarAccess {
                Button(calendar.schedule == nil ? "Check My Schedule" : "Also Check My Calendar", systemImage: "calendar.badge.clock") {
                    Task { await calendar.enable() }
                }
                .disabled(calendar.requesting)
            }
            Picker("Calendar Alert", selection: $reminder) {
                Text("Calendar Default").tag(nil as TimeInterval?)
                Text("15 minutes before").tag(TimeInterval(900))
                Text("30 minutes before").tag(TimeInterval(1800))
                Text("1 day before").tag(TimeInterval(86400))
            }
            .pickerStyle(.menu)
            .disabled(article.scheduleStatus(in: calendar.schedule) == .alreadyAdded)
            Button("Add to Calendar", systemImage: "calendar.badge.plus") { showEditor = true }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .disabled(article.scheduleStatus(in: calendar.schedule) == .alreadyAdded)
            Text("Saved calendar events won’t update automatically if the organizer makes changes.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .sheet(isPresented: $showEditor) {
            CalendarEditor(article: article, start: start, reminder: reminder)
                .ignoresSafeArea()
        }
    }
}
