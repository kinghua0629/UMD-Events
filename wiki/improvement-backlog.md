---
type: synthesis
tags: [backlog, bugs, ideas]
updated: 2026-12-26
sources: [raw/2026-12-25-event-planning.md, raw/2026-12-25-bug-fix-request.md, raw/2026-12-26-feature-ideas-probe.md]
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

## Added on 2026-12-26
- [[siri]], and final exam times with reminders ([[class-schedule]]).

## Added on 2026-12-25
- [[story-images]] and [[campus-map]].
- [[class-schedule]], [[terps-home-games]] and [[umd-alerts]]. Date-only events no longer show as midnight.
- 60-day event window ([[terplink-events]]), saved-event reminders and change alerts ([[event-planning]]).

## Ideas, in suggested order
Reviewed on 2026-12-26 with data probes (`raw/2026-12-26-feature-ideas-probe.md`).
1. Registration deadlines (schedule adjustment, last day to drop) as events with reminders, from the Registrar.
2. TerpLink posters: 17 of 52 events have one. `FeedImage.addingPosters` already matches them but isn't called ([[story-images]]).
3. Reading the stored `content` in the app, translating it, and translating list titles in one go.
4. A daily AI brief ([[summarizer]]). Needs a real device to test.
5. Smaller: away games as an option, summer terms, today's library hours on the [[campus-map]], course GPA from PlanetTerp, stories in Spotlight, a Control Center button.

## Blocked
- Dining hall menus: the menu site didn't respond to the probe. Try again on another network and during the semester.
- Live Shuttle-UM buses: umd.io's live data no longer works, and no public replacement was found.
- iPad and Mac: a Mac Catalyst build compiles with two project settings, but the user decided on 2026-12-25 not to do it for now.
