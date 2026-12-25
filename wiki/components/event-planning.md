---
type: component
tags: [events, calendar, widget]
updated: 2026-12-25
sources: [raw/2026-12-25-event-planning.md]
---
# Event planning

The Events tab combines quick filters with the existing search and time menu in [[ui]]. Campus-day filters use America/New_York. Ended items disappear from the default list, but bookmarks and explicit history searches can show retained items. A missing or invalid end defaults to one hour for display eligibility, conflict checks and calendar drafts.

## Calendar

`UMDEvents/Events/CalendarAccess.swift` separates calendar drafts from reading the user's schedule. EventKitUI presents a draft, optionally with a relative alarm. The user saves it and retains control of the copy. The app never writes back organizer edits to Calendar. Changes in the source are handled by [[refresh-pipeline]].

Full access is requested on demand. Busy blocks from the past day through the event window (`EventPlanning.horizon`, 60 days) plus a day are considered. Free, cancelled, declined and all-day events are ignored: holidays, birthdays and deadlines don't occupy the day. Times outside this window remain unknown. Overlap excludes touching boundaries. A gap of less than 15 minutes after another item is flagged. An event with the same URL and start is marked as already added unless another entry conflicts. Classes come from [[class-schedule]] or the user's calendar; either is enough for conflict checks.

Date-only events (`Article.isAllDay`) show no time, get no conflict check and no reminder, and are added to Calendar as all-day.

## Saved-event reminders

Bookmarking an event schedules a local notification before it starts (Settings → Saved Events; default 30 minutes, or off). `UMDEvents/Events/EventReminders.swift` rebuilds the whole set from the store after each refresh, bookmark change and setting change, so moved, cancelled and unsaved events need no separate handling. iOS allows 64 pending notifications per app, so only the nearest 60 are scheduled. Triggers use absolute time. A reminder time already in the past is skipped.

When the organizer moves or cancels a bookmarked event, the pipeline posts one notification per change ([[notifications]]). Changes are only found on refresh, so a last-minute one can be missed. Reminders are separate from calendar alerts; using both gives two alerts.

## Widget

`UMDEventsWidget/` and the app share `Shared/Campus.entitlements` and `Shared/CampusSnapshot.swift`. The main SwiftData store stays in the app container. After refresh and source toggles the app writes a JSON snapshot to the App Group for enabled built-in sources only. Calendar blocks, bookmarks and custom feeds stay out of the snapshot. It holds the next 150 events, one timeline entry each. The timeline advances at distinct event starts. Events in the next 6 days show the weekday, later ones the date (`CampusSnapshot.Event.timeFormat`). Changes trigger a reload. The URL scheme routes a tapped story through the same ID-based navigation as [[notifications]].

See [[testing-and-debugging]] for device checks and [[bundle-identifier]] for signing.
