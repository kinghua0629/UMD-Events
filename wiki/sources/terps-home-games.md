---
type: source
tags: [source, events, sports, ical]
updated: 2026-12-25
sources: [raw/2026-12-25-schedule-games-alerts-request.md]
---
# Terps home games (umterps.com calendar)

Game calendar of Maryland Athletics. Category: **Events**, not Sports, so bookmarks, reminders, conflict checks and the widget work without special cases ([[event-planning]]). ID `umterps-games`. News is a separate feed: [[maryland-athletics]].

- Feed: `https://umterps.com/calendar.ashx/calendar.ics`.
- Only home games are kept (location starts with "College Park"): 32 of 88 entries in the 60 days from 2026-12-25. Away games and radio shows would bury campus events. A few entries have no location and are dropped too.
- `UMDEvents/Fetching/CampusFeeds.swift` removes result prefixes such as `[W]`, the city before the venue, the repeated title and streaming links, and swaps the `admin.` host in links.
- Games without a set time are date-only → `Article.isAllDay` ([[data-model]]).
- A meet with several opponents is listed once per opponent.
