---
type: component
tags: [events, classes, schedule]
updated: 2026-12-25
sources: [raw/2026-12-25-schedule-games-alerts-request.md]
---
# Class schedule

Settings → Class Schedule lets the user pick their sections, so [[event-planning]] can spot conflicts without classes being in Apple Calendar or calendar access being granted. Code: `UMDEvents/Events/ClassSchedule.swift`, `UMDEvents/Views/ClassScheduleView.swift`.

- **Lookup**: `CourseCatalog` queries umd.io, an unofficial public API. Only the course code and term are sent. No Testudo login.
- **Storage**: picked sections live in `AppSettings.classes` (UserDefaults, on the device). They are a copy: a changed class time needs the section to be added again. Adding another section of the same course and term replaces the first.
- **Term dates**: `AcademicTerm.all` is typed in from the Provost's calendar through Spring 2029, because the API has none. Terms not listed can't be picked. Extend the table each year. Summer is left out because its sessions overlap.
- **Busy time**: `Schedule.classBlocks` expands weekly meetings in campus time and skips breaks. `CalendarAccess` merges them with calendar entries. Final exams aren't included.
