# UMD Events

A SwiftUI iPhone app for UMD news and campus events. Feeds, optional Apple Intelligence summaries, bookmarks and schedule matching run locally.

## Run and test

Use Xcode with the iOS 26 SDK or later and an installed iPhone simulator runtime. No package installation or server is required. Open `UMDEvents.xcodeproj`, select the **UMDEvents** scheme and an iPhone, and press Run. Replace the simulator name below if needed.

```sh
xcodebuild test -scheme UMDEvents -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath build
xcodebuild -scheme UMDEvents -configuration Release -destination 'generic/platform=iOS' -derivedDataPath build CODE_SIGNING_ALLOWED=NO build
python3 tools/wiki_lint.py
```

For device installation or distribution, use an Apple development team that supports App Groups. Both the app and widget must be provisioned for `group.com.kinghua.UMDEvents`. If using a different group, update both `Shared/Campus.entitlements` and `Shared/CampusSnapshot.swift`. Keep the widget bundle ID under the app's bundle ID. For a signed archive use Xcode Product → Archive or run the following with signing configured.

```sh
xcodebuild archive -scheme UMDEvents -configuration Release -destination 'generic/platform=iOS' -archivePath build/UMDEvents.xcarchive
```

## Plan an event

- In Events, combine Free Food, Fits My Schedule and Saved Only. Use the filter menu for Today, Tomorrow and This Weekend in Maryland time. Swipe right to bookmark a listing or tap the bookmark in its details.
- Add your classes in Settings → Class Schedule, or allow full calendar access with Check My Schedule. Either one is enough to find conflicts. Conflicts stay on this device. Back-to-back events and breaks under 15 minutes are flagged but still fit.
- Bookmark an event to get a reminder before it starts and an alert if the organizer moves or cancels it. Set the time or turn these off in Settings → Saved Events.
- Add to Calendar opens a system draft. Check the proposed alert, time and location before saving. Events without a valid end use one hour. Organizer edits update the app on refresh but do not change calendar copies.
- Refresh once, then add UMD Events to the Home or Lock Screen. The widget shows the next public campus event and, when space allows, a news headline. Tap a listing to open its details.

See [the project wiki](wiki/index.md) for architecture and device checks.
