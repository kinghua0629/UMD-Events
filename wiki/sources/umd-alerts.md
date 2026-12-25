---
type: source
tags: [source, news, alerts, rss]
updated: 2026-12-25
sources: [raw/2026-12-25-schedule-games-alerts-request.md]
---
# UMD Alerts (alert.umd.edu)

UMPD safety alerts and notices. Category: News. Kind: `rss`. ID `umd-alerts`.

- Feed: `https://alert.umd.edu/rss.xml`, 4.5 MB with years of history. `FeedSource.byteLimit` stops the download after 250 KB (about 30 items). The parser accepts the cut-off XML because complete items were read before the error.
- `UMDEvents/Fetching/CampusFeeds.swift` drops the monthly test and anything older than 60 days, which matches pruning in [[refresh-pipeline]].
- The text is kept up to 8,000 characters instead of 1,000, and never goes to the [[summarizer]]: safety instructions shouldn't be shortened or reworded.
- Each new alert less than a day old gets its own notification, with its own switch in Settings ([[notifications]]). Older ones appear silently.
- **Not real time.** iOS decides when background refresh runs. The app says so in Settings and under each alert.
