---
type: guide
tags: [guide, testing]
updated: 2026-12-25
sources: [raw/2026-11-02-simulator-findings.md]
---
# Testing & debugging

Current verification status: see [[overview]].

```sh
# unit tests (Swift Testing, 59 tests)
xcodebuild test -scheme UMDEvents -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath build
# launch in Chinese, skip the notification prompt, open a story directly (DEBUG-only flags)
xcrun simctl launch <device> com.kinghua.UMDEvents -AppleLanguages "(zh-Hans)" -AppleLocale zh_CN \
  -skipNotificationPrompt -openArticle "diamondback|https://dbknews.com/?p=487323"
xcrun simctl io <device> screenshot out.png
# inspect the store
sqlite3 "$(find "$(xcrun simctl get_app_container <device> com.kinghua.UMDEvents data)" -name default.store)" \
  "select ZSOURCEID, ZDATEISESTIMATED, ZENRICHED, substr(ZTITLE,1,40) from ZARTICLE limit 20;"
```

- **Live feed check without the simulator:** compile the fetching files with a small `main.swift` via `swiftc`
  (`UMDEvents/Fetching/*.swift` + `Models/FeedSource.swift` + `Models/DefaultSources.swift` + `Events/EventPlanning.swift`). Use top-level code, not
  `-parse-as-library`.
- **Must test on a device** (iPhone 15 Pro or newer, Apple Intelligence on): AI summaries, translation, background
  refresh (debugger command in [[background-refresh]]), notification delivery and deep link.
- Simulator limitations are listed in [[gotchas]].

- `UMDEventsTests/FeedFiltersTests.swift` covers multi-term search across fields, combined source/category/read filters, event time boundaries, and welcome/interest persistence using isolated UserDefaults.
- Latest native navigation revision builds successfully. The Chinese welcome page was visually inspected in the simulator; final tab overflow and all filter controls still need interactive visual verification.

- `UMDEventsTests/RegressionTests.swift` has one test per bug in [[improvement-backlog]].
- To see a reminder fire, bookmark an event, then relaunch with `-eventReminderLead <seconds from now to the start, minus 25>`. Launch arguments override settings without saving them.
- For [[event-planning]], check calendar permission denial and grant separately, save a draft with an alert and check that a conflicting class changes the list. Then revoke access and check the filter clears.
- Checked in the iOS 27.3 simulator on 2026-12-25 (English): small and medium widgets with live data, event and news taps after a cold launch, and switching to news when TerpLink is turned off. The Lock Screen widget, Chinese text and signed App Group access are unchecked.
- On a signed build, add both widget sizes and a rectangular Lock Screen widget. Verify an event tap and a news tap open the correct details after a cold launch. Disable the source and confirm the snapshot updates.
- Later on 2026-12-25 all 28 tests passed in the iOS 27.3 simulator; the next note describes the earlier run.
- The 2026-12-25 build environment could compile the iOS test bundle but could not connect to CoreSimulator. All test files ran against the matching models and services in a temporary macOS Swift package.
- To try the class features without saving a class, pass `-classSections "<hex>"` at launch, where the hex is the JSON of `[ClassSection]`. It only lasts for that launch (UserDefaults argument domain).
