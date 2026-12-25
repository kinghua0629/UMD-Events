---
type: component
tags: [component, swiftui, ui]
updated: 2026-12-25
---
# UI

- `ContentView`: native `TabView`, ordered All, News, Search, Events, More. Search is a regular third tab so the system can display it centrally, rather than pinning a search-role tab to the trailing edge. More lists Sports, Departments and the [[campus-map]]. Each tab keeps its own `NavigationStack` and path. No custom bottom navigation is drawn. Settings remains a toolbar gear. See [[bottom-tab-navigation]].
- `FeedListView`: `@Query` per category. "All" includes events and follows saved interests; global search includes all downloaded categories regardless of interests; Events is sorted by `eventStart` ascending; the rest by
  `published` descending. All and global search mix past news with coming events, so they sort by distance from now (`Article.distance`). Disabled sources are hidden everywhere except Saved Only. AI-unavailable banner, empty/loading/no-match states, pull to refresh. Each list retains independent search and filters for source, reading status and time (7/30 days or upcoming events); global search also filters by category. Search matches all whitespace-separated terms across original/translated titles, summaries, body, source and location.
- `ArticleRow`: unread dot, source, ✨ when an AI summary exists, relative date (hidden when `dateIsEstimated`),
  `listTitle`, event time/location, 3-line summary, and a photo when there is one ([[story-images]]).
- `ArticleDetailView`: title, [[translation]] button, date or event info, `SummaryCard` (AI or original, key points,
  "Summarizing on device…"), "Read Full Article" (SFSafariViewController), share. Marks the article read and
  summarizes on demand.
- `WelcomeView`: first-run welcome with category interests, Get Started and Explore Everything. Preferences persist in UserDefaults and can be changed in Settings. Notification permission is requested after completion.
- `SettingsView`: editable interests, AI status, per-category notification toggles, refresh interval, test notification, per-source
  toggles, add/delete custom feeds, last refresh and per-source errors.
- The accent color is UMD red `#E21833`. The [app icon](../../UMDEvents/Assets.xcassets/AppIcon.appiconset/AppIcon.png) uses a white calendar page, a red M and gold binding tabs. The asset is an opaque 1024 × 1024 PNG. iOS applies the corner mask. See the [iPhone Home Screen](../images/AppIcon-HomeScreen.jpg).

Event details include calendar draft and alert controls, a link to the [[campus-map]] or Apple Maps for physical locations, and a View Event action. A saved event shows its reminder time; Settings has a Saved Events section. Toggle bookmarks through `AppEnvironment.toggleSaved`, which saves and updates reminders. Saved Only is available from every filter menu. See [[event-planning]] for the Events shortcuts and widget.
