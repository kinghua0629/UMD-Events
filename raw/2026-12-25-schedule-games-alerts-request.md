# Class schedule, games and alerts request

> 接着做后面的，顺便问一下，这个软件可以支持英语吗

"The rest" refers to the next items in the improvement backlog: class schedule import, game schedule, UMD Alerts.

## Probes on 2026-12-25
- `https://api.umd.io/v1/courses/sections?course_id=CMSC132&semester=202701&per_page=100`: JSON list. Course codes must be upper case; unknown ones return `[]`. Days look like `MWF` and `TuTh`, times like `11:00am`, and online sections have empty strings. No term dates.
- `https://provost.umd.edu/calendar`: official term dates. Spring 2027 classes run January 27 to May 11, with break March 14 to 21.
- `https://umterps.com/calendar.ashx/calendar.ics`: 262 entries, 88 in the next 60 days, 32 of them at home. Undecided times are date-only. Also lists radio shows.
- `https://alert.umd.edu/rss.xml`: 908 items, 4.5 MB, no compression, ranges or caching. The first 30 items take about 250 KB. Order is only roughly newest first. Includes a monthly "UMD Alert Test".
