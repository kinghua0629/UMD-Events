---
type: component
tags: [component, background, swiftdata]
updated: 2026-12-25
sources: [raw/2026-11-02-initial-plan.md, raw/2026-11-02-feed-probe.md]
---
# Refresh pipeline

`UMDEvents/Background/RefreshPipeline.swift`: a `@ModelActor` with its own SwiftData context, so the same code runs
from pull-to-refresh and from [[background-refresh]]. Entry point: `AppEnvironment.refresh(summarizeLimit:)`
(10 in the foreground, 3 in the background).

## Steps
1. **Fetch**: `FeedFetcher.fetchAll` runs every enabled source in a TaskGroup ([[feed-parsing]]). Failures are
   collected per source name and shown in Settings → Status.
2. **Insert**: ID = `"<sourceID>|<guid>"`; existing event IDs update in place, including time, location, Free Food and explicit cancellations. A changed time or place, or a cancellation, of a bookmarked event is reported for a notification unless the event is over. Changes invalidate stale summaries and translations while preserving bookmarks and read state. Other duplicates are skipped. Items from a source that has never succeeded
   before (`AppSettings.knownSourceIDs`) are inserted with `notified = true`, so a new source's backlog doesn't spam.
3. **Prune**: preserve bookmarks. Remove unsaved non-events older than 60 days (by `firstSeen`); events that ended over a day ago. A story its feed still lists is kept, and a source that failed this time is skipped; otherwise the next refresh would insert the story again as new. Turning a source off also drops it from `knownSourceIDs`, so turning it back on doesn't notify for a backlog.
4. **fillFromPages**: up to 40 stories that aren't enriched and lack a date or a photo ([[story-images]]) get their article pages fetched **in parallel,
   with no AI**, for real dates, photos, descriptions and body text. Without this, scraped stories all read "now" and
   crowd the top of the list.
5. **Enrich + summarize**: newest-first, `limit` non-event items without an AI summary (fewer than 2 attempts).
   Fetch the page if the text is thin, then call [[summarizer]]. If AI is unavailable, only enrich.
   Checks `Task.isCancelled` between items (background time runs out).
6. **Notify**: see [[notifications]] for readiness rules.

Steps 4 and 5 leave `enriched` false after a temporary failure (offline, timeout, 5xx, cancelled) and retry on later refreshes for a day after `firstSeen`. A 404 is final. Without the page, step 5 skips the summary, since one made from a teaser would be permanent.

Known stories stored without a date take one from the listing when it has it (`Article.applyListingDate`).

## Invariants
- Never notify for the first fetch of a source.
- Events: never auto-summarized, notifications opt-in.
- `Article.dateIsEstimated` is false for events (they have `eventStart`), otherwise events starve step 4 — see [[gotchas]].

The app publishes the public widget snapshot and rebuilds saved-event reminders after refresh. See [[event-planning]].

`store` also returns `newAlerts` for [[umd-alerts]]. Alerts are marked notified at once and are excluded from enrichment and summaries.
