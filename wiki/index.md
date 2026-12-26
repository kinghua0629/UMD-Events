# Wiki index

Catalog of every page. Read this first when answering a question; update it on every ingest.
Format: `[[page]]` — one-line summary.

## Overview
- [[overview]] — what the app is, constraints, how it works, current status
- [[gotchas]] — bugs hit, simulator limitations, lessons learned
- [[improvement-backlog]] — fixed and open bugs, plus feature ideas, from the 2026-12-25 review

## Sources (entities)
- [[maryland-today]] — official news; HTML scrape (no RSS), dates from article pages
- [[diamondback]] — student newspaper; WordPress RSS with full content
- [[terplink-events]] — public events ICS; 12 h–60 d window, not auto-summarized
- [[terps-home-games]] — umterps.com calendar; home games shown as events
- [[umd-alerts]] — safety alerts; limited download, no AI, own notifications
- [[maryland-athletics]] — umterps.com RSS; sports
- [[umd-cs]] — CS department RSS at /feeds/news/all (beware the HTML "rss.xml")
- [[umd-engineering]] — Clark School; HTML scrape, truncated titles and date-prefixed cards

## Components
- [[event-planning]] — bookmarks, reminders, schedule matching, calendar drafts and widgets
- [[class-schedule]] — section lookup on umd.io, term dates, busy time, final exams
- [[siri]] — App Intents, spoken phrases, what Siri can answer
- [[campus-map]] — building data, codes, matching event locations and classes
- [[story-images]] — where photos come from, sizes, caching
- [[refresh-pipeline]] — fetch → insert → prune → fill dates → summarize → notify
- [[summarizer]] — Foundation Models, @Generable summary, language and fallback rules
- [[translation]] — on-device Translate button for non-English systems
- [[feed-parsing]] — RSS/Atom, iCal, HTML list scraping, article extraction
- [[data-model]] — FeedSource, Article (@Model), AppSettings
- [[background-refresh]] — BGAppRefreshTask scheduling and debugging
- [[notifications]] — one-per-refresh local notifications, readiness, deep link
- [[ui]] — tabs, list, detail, settings
- [[localization]] — string catalogs, follow-the-system language rule

## Decisions
- [[local-only-no-server]] — no backend; iOS controls refresh timing
- [[regex-html-instead-of-swiftsoup]] — zero dependencies
- [[terplink-instead-of-calendar]] — calendar.umd.edu has no feed
- [[bottom-tab-navigation]] — categories as a bottom Liquid Glass tab bar
- [[native-swiftui-over-cross-platform]] — Liquid Glass and Apple-only APIs
- [[bundle-identifier]] — com.kinghua.UMDEvents

## Guides
- [[adding-a-source]] — probing feeds, DefaultSources, htmlList rules
- [[testing-and-debugging]] — test/launch/screenshot/sqlite recipes, device-only checks

## Raw sources (immutable, in `raw/`)
- `raw/2026-11-02-initial-plan.md` — the approved implementation plan
- `raw/2026-11-02-user-decisions.md` — the user's requirements and follow-up requests
- `raw/2026-11-02-feed-probe.md` — which UMD URLs have feeds, plus HTML structure notes
- `raw/2026-11-02-simulator-findings.md` — what the simulator can't do

- `raw/2026-11-02-welcome-search-request.md` — welcome, interest selection, global and per-section search/filter request

- `raw/2026-11-02-search-tab-clarification.md` — global search belongs in the final navigation item

- `raw/2026-11-02-centered-search-request.md` — center the bottom search item

- `raw/2026-11-02-duplicate-navigation-report.md` — duplicate navigation layer after centering search

- `raw/2026-11-02-native-tabs-request.md` — restore system-native navigation instead of a custom bar

- `raw/2026-12-25-event-planning.md` — event planning priorities
- `raw/2026-12-25-bug-fix-request.md` — fix the reviewed bugs before adding features
- `raw/2026-12-25-saved-event-alerts-request.md` — go-ahead for the longer event window and saved-event alerts
- `raw/2026-12-25-widget-test-request.md` — request to test the widget
- `raw/2026-12-25-schedule-games-alerts-request.md` — go-ahead for class schedule, games and alerts, with probes
- `raw/2026-12-25-feed-images.md` — first request for pictures
- `raw/2026-12-25-images-map-request.md` — story images and campus map, with building data probes
- `raw/2026-12-26-feature-ideas-probe.md` — feature ideas request with data source probes
- `raw/2026-12-26-siri-exams-request.md` — Siri and final exam reminder requests, with the exam rules
