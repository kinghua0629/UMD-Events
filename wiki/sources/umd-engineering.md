---
type: source
tags: [source, department, html-scrape]
updated: 2026-12-25
sources: [raw/2026-11-02-feed-probe.md]
---
# A. James Clark School of Engineering (eng.umd.edu)

Category: Departments. Kind: `htmlList` (no RSS; `/news/rss` is 404).

- List URL: `https://eng.umd.edu/news`; link rule `^https://eng\.umd\.edu/news/story/[^/?#]+$`; `titlePrefix` "Read more about ".
- aria-label titles can be truncated ("…Future of Organ..."): the page's `og:title` replaces them during enrichment.
- Some cards use "October 23, 2026  Title" as link text → `HTMLListScraper.splitLeadingDate` turns that into a
  date + clean title.
- Story pages have no publish-date meta. The date comes from `<p class="meta--publish-data">` directly before the headline link (`HTMLListScraper.trailingDate`). On 2026-12-25 this dated all 10 listed stories; before, 3 had none and stuck to the top.
- `og:title` is double-encoded (`&amp;amp;`) → `metaContent` decodes twice ([[gotchas]]).
