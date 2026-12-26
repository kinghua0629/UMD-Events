---
type: component
tags: [siri, app-intents, shortcuts]
updated: 2026-12-26
sources: [raw/2026-12-26-siri-exams-request.md]
---
# Siri and Shortcuts

Uses Apple's App Intents, so Siri, the Shortcuts app and Spotlight can run the app's actions without setup. Code: `UMDEvents/Siri/`.

- **Actions** (`CampusIntents.swift`): events for today, tomorrow or the weekend; free food; news; next class; final exams ([[class-schedule]]); show a building on the [[campus-map]]. Settings has a link to them.
- **Answers** (`CampusAnswers.swift`) are plain functions over stored data, so they are testable and need no network. They can be as old as the last refresh. Siri says up to 3 items and shows up to 5; tapping a story or event opens it.
- **Privacy**: next class and final exams need an unlocked iPhone, because they say where the user will be.
- **Phrases** (`CampusShortcuts.swift`) must contain the app's name, an Apple rule. Chinese versions are in `AppShortcuts.xcstrings`, one entry per shortcut keyed by its first phrase. Adding or reordering phrases means updating both. An app can have at most 10 shortcuts; 6 are used.
- **Opening the app** goes through `AppEnvironment.pendingArticleID` and `pendingBuildingID`, like notifications ([[notifications]]).

Checked in the simulator by running next class (English) and today's events (Chinese) from Shortcuts. Speaking to Siri is **not yet verified on a device**.
