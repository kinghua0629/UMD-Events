---
type: synthesis
tags: [gotchas, lessons]
updated: 2026-12-25
sources: [raw/2026-11-02-simulator-findings.md, raw/2026-11-02-feed-probe.md]
---
# Gotchas & lessons learned

Context: [[overview]].

## Data / parsing
- **`HTMLText.plain` early return** skipped whitespace normalization for tag-free text (ICS descriptions kept trailing
  spaces). Fixed: always normalize. ([[feed-parsing]])
- **Events starved `fillMissingDates`** (now `fillFromPages`): events have no `published`, so they were flagged `dateIsEstimated` and filled
  the 40-item batch. Fixed: estimated only when there's no `eventStart` either. ([[refresh-pipeline]])
- **Undated scraped stories all showed "now"** and sorted on top. Fixed by fetching their pages immediately, and
  hiding the date while it's still estimated.
- **Long-running TerpLink "events"** (Aug–May club operations) crowded the list. Fixed with the 12 h start window. ([[terplink-events]])
- **Double-encoded `og:title`** on eng.umd.edu. ([[umd-engineering]])
- **`cs.umd.edu/news/rss.xml` returns 200 HTML**: always check the content type, not just the status. ([[umd-cs]])

## Simulator
- Foundation Models: `modelNotReady` → AI path untested there. ([[summarizer]])
- Translation: every pair `.unsupported` → button force-shown under `targetEnvironment(simulator)`. ([[translation]])
- `simctl privacy grant notifications` fails (TCC). A pending permission prompt survives reinstall until reboot;
  use `-skipNotificationPrompt`.

## SwiftUI
- A segmented Picker in `.safeAreaInset(edge: .top)` hid the large title → replaced by tabs ([[bottom-tab-navigation]]).
- `await` inside `&&` is an autoclosure error: write `if a { x = await f() }`.

## Event filters
Default expiry must leave explicitly requested past periods and saved items accessible. The original week filter regression test caught this during [[event-planning]].

## Refresh and navigation
- **Pruning by age alone re-adds stories**: [[umd-cs]] lists about 95 days of news, so stories pruned at 60 days returned as new. Prune only what the feed has dropped. ([[refresh-pipeline]])
- **More than five tabs on iPhone** nests a `NavigationStack` in the system More controller and doubles the navigation bar. ([[bottom-tab-navigation]])
- **An `async` method on a SwiftData model leaves the caller's actor** unless it takes `isolation: isolated (any Actor)? = #isolation`. See `Article.enrich`.
- **Widening the event window made the widget ambiguous**: "Fri 12:00" was fine for 7 days but not for 60. Check every place that shows a time when a range changes. ([[event-planning]])
- **`LabeledContent` with an empty value loses its accessibility label** inside a `NavigationLink`: VoiceOver had nothing to read. Use `.badge(count)`. ([[class-schedule]])
