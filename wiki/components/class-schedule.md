---
type: component
tags: [events, classes, schedule]
updated: 2026-12-26
sources: [raw/2026-12-25-schedule-games-alerts-request.md, raw/2026-12-26-siri-exams-request.md]
---
# Class schedule

Settings → Class Schedule lets the user pick their sections, so [[event-planning]] can spot conflicts without classes being in Apple Calendar or calendar access being granted. Code: `UMDEvents/Events/ClassSchedule.swift`, `UMDEvents/Views/ClassScheduleView.swift`.

- **Lookup**: `CourseCatalog` queries umd.io, an unofficial public API. Only the course code and term are sent. No Testudo login.
- **Storage**: picked sections live in `AppSettings.classes` (UserDefaults, on the device). They are a copy: a changed class time needs the section to be added again. Adding another section of the same course and term replaces the first.
- **Term dates**: `AcademicTerm.all` is typed in from the Provost's calendar through Spring 2029, because the API has none. Terms not listed can't be picked. Extend the table each year. Summer is left out because its sessions overlap.
- **Busy time**: `Schedule.classBlocks` expands weekly meetings in campus time and skips breaks. `CalendarAccess` merges them with calendar entries. [[siri]] uses the same blocks for the next class.

## Final exams
`UMDEvents/Events/FinalExams.swift` works out each exam from the section. The timetable is bundled, taken from the Registrar's page on 2026-12-26; only Spring 2027 is in it so far. **Add each new term when the Registrar posts it**, and check for corrections, since the app doesn't download changes.

- Order: common exam by exact course code, then the evening rule (6 p.m. or later), then the standard table by the lecture's days and start time.
- No time is shown when the table doesn't settle it: other start times, mixed days, a lecture without a set time, Thursday evenings (the exam period has two Thursdays), or a term without a table. A missing time is better than a wrong one.
- The app can't know whether a class has a final or where it is, so the text points to Testudo.
- Overlapping exams and more than three in a day are flagged. Exams also count as busy time.
- Reminders: 1 day (default), 3 days or 1 week before, plus one an hour before. They share `EventReminders` and its 60-notification limit with saved events. See [[notifications]].
