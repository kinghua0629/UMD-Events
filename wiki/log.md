# Wiki log

Append-only. Each entry starts with `## [YYYY-MM-DD] <op> | <title>` (op: ingest, query, lint, change).
`grep "^## \[" wiki/log.md | tail -5` shows recent activity.

## [2026-11-02] ingest | Initial plan and user decisions
Created [[overview]], [[local-only-no-server]], [[bundle-identifier]] from `raw/2026-11-02-initial-plan.md` and
`raw/2026-11-02-user-decisions.md`.

## [2026-11-02] ingest | Feed probe
Created the six source pages, [[feed-parsing]], [[terplink-instead-of-calendar]], [[regex-html-instead-of-swiftsoup]].

## [2026-11-02] change | First implementation
Documented [[refresh-pipeline]], [[summarizer]], [[data-model]], [[background-refresh]], [[notifications]], [[ui]],
[[localization]]. Logged parsing bugs in [[gotchas]].

## [2026-11-02] query | Cross-platform vs Liquid Glass
Filed the answer as [[native-swiftui-over-cross-platform]].

## [2026-11-02] change | Bottom tab navigation
[[bottom-tab-navigation]]; updated [[ui]].

## [2026-11-02] change | Translate button
Created [[translation]] from the user request and `raw/2026-11-02-simulator-findings.md`; updated [[data-model]],
[[localization]], [[gotchas]].

## [2026-11-02] lint | Initial health check
Ran `tools/wiki_lint.py`; no broken links or orphans.

## [2026-11-02] change | Welcome, interests and search

Added first-run welcome and persisted interests, a bottom global search entry, and independent per-section keyword/source/read/time filters. Global search covers all downloaded categories; All follows interests including events. Added Chinese strings and filter/settings regression tests. See [[ui]] and [[data-model]].

## [2026-11-02] change | Search as the final navigation tab

Moved global search from a bottom button/sheet into the final native Search tab, following the user clarification. Retains filters and a separate navigation stack. See [[ui]] and [[bottom-tab-navigation]].

## [2026-11-02] change | Center search navigation

Centered Search in a custom bottom navigation bar with equally sized category groups. Retained category pages and navigation stacks. See [[ui]] and [[bottom-tab-navigation]].

## [2026-11-02] change | Remove duplicate navigation layer

User reported a second navigation layer after centering Search. Removed the system TabView container while retaining independent navigation stacks in ZStack pages. Only the custom bottom bar remains. See [[ui]] and [[bottom-tab-navigation]].

## [2026-11-02] change | Restore native tab navigation

Removed custom navigation and ZStack switching at the user’s request. Restored native TabView with Search as the third regular tab. System overflow controls compact layouts. See [[ui]] and [[bottom-tab-navigation]].

## [2026-11-02] change | Reconcile wiki for GitHub publication

Rewrote [[bottom-tab-navigation]] around the final native TabView decision; updated [[overview]], [[localization]] and [[testing-and-debugging]] for welcome/preferences, search/filter behavior, test coverage and remaining visual checks.

## [2026-12-25] change | Campus event planning
Added [[event-planning]], Free Food and schedule filters, calendar drafts, bookmarks, map links, same-ID updates and a public-feed widget. Added 11 tests and documented device verification.

## [2026-12-25] query | What to improve or add next
Reviewed the working tree against live feeds and the simulator. Filed bugs and ideas as [[improvement-backlog]]; updated test status in [[overview]] and [[testing-and-debugging]].

## [2026-12-25] change | Fix the seven reviewed bugs
Pruning, retries, listing dates, all-day conflicts, disabled sources, mixed-list order and the double navigation bar. Added 9 regression tests; checked the 60-day case, More navigation and disabled sources in a simulator. See [[improvement-backlog]].

## [2026-12-25] change | Longer event window and saved-event alerts
Events now cover 60 days. Bookmarked events get a reminder and organizer-change notifications. Added 5 tests and saw a reminder arrive in the simulator; change notifications are covered by tests only. See [[event-planning]], [[notifications]], [[terplink-events]].

## [2026-12-25] change | Test the widget and show dates for later events
Checked small and medium widgets in the simulator. Events beyond 6 days now show the date instead of the weekday. See [[event-planning]] and [[testing-and-debugging]].

## [2026-12-25] change | Class schedule, home games and UMD Alerts
Added section lookup with official term dates, home games as events, and safety alerts with their own notifications. Fixed date-only events showing as midnight. 9 new tests. Checked in the simulator with live data: section search, a real class conflict, 32 games, 10 alerts, no backlog notifications. Alert notifications are covered by tests only. See [[class-schedule]], [[terps-home-games]], [[umd-alerts]].

## [2026-12-25] change | Story images and campus map
Lists and story pages show publisher photos, and new stories without one get it from the article page. Added an offline list of 152 campus places with search, filters, class buildings and links from event locations. 7 new tests. Checked in the simulator in English and Chinese; a fresh fetch gave all 27 news stories a photo. Walking directions open Apple Maps, but the route itself wasn't checked. See [[story-images]], [[campus-map]].

## [2026-12-25] change | Calendar app icon
Replaced the UMD wordmark and gold stripe with a red, white and gold calendar design. Verified the installed icon on the iPhone 18 Pro simulator Home Screen. See [[ui]] and `raw/2026-12-25-app-icon-request.md`.

## [2026-12-26] query | What else to add
Probed final exams, deadlines, TerpLink posters, menus, buses and library hours. Reordered the ideas and listed what is blocked in [[improvement-backlog]].

## [2026-12-26] change | Siri and final exam reminders
Added six App Intents with English and Chinese phrases, and exam times for saved classes with overlap warnings and reminders. 13 new tests. Checked in the simulator: two actions run from Shortcuts, a building opened on the map, the exam list in Chinese, and an exam reminder delivered. Speaking to Siri still needs a device. See [[siri]], [[class-schedule]].
