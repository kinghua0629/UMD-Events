---
type: synthesis
tags: [backlog, bugs, ideas]
updated: 2026-12-25
sources: [raw/2026-12-25-event-planning.md, raw/2026-12-25-bug-fix-request.md]
---
# Improvement backlog

Review of the working tree on 2026-12-25, checked against live feeds and an iOS 27.3 simulator.

## Fixed on 2026-12-25
Requested in `raw/2026-12-25-bug-fix-request.md`. Each has a test in `UMDEventsTests/RegressionTests.swift`.
1. Stories older than 60 days came back as new and unread while their feed still listed them → [[refresh-pipeline]].
2. Two navigation bars for Sports and Departments → [[bottom-tab-navigation]].
3. All-day calendar entries conflicted with the whole day → [[event-planning]].
4. Disabled sources stayed visible → [[ui]].
5. Cancelled summaries and offline page downloads counted as permanent failures → [[summarizer]], [[refresh-pipeline]].
6. Undated Clark School stories stuck to the top → [[umd-engineering]].
7. Events in All sorted by download time → [[ui]].

## Open bugs (from code)
- Event times use the device time zone while Today/Tomorrow use Eastern.
- `http://` custom feeds are accepted, but there is no App Transport Security exception, so they fail.

## Added on 2026-12-25
- [[story-images]] and [[campus-map]].
- [[class-schedule]], [[terps-home-games]] and [[umd-alerts]]. Date-only events no longer show as midnight.
- 60-day event window ([[terplink-events]]), saved-event reminders and change alerts ([[event-planning]]).

## Ideas, in suggested order
1. Batch title translation in lists, in-app reading of stored `content`, Siri/Spotlight, and a daily AI brief.
2. Away games as an option, final exams, and summer terms in the class schedule.
