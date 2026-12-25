---
type: component
tags: [map, ui, events, classes]
updated: 2026-12-25
sources: [raw/2026-12-25-images-map-request.md]
---
# Campus map

More → Campus Map: an Apple map with 152 campus places. Code: `UMDEvents/Map/CampusMapView.swift`, `UMDEvents/Map/CampusBuilding.swift`.

- **Data**: `UMDEvents/Map/CampusBuildings.json` ships with the app, so search and markers need no network (map tiles do). Building numbers and current names come from the UMD Facilities building inventory, coordinates and most codes from umd.io. The coordinates of Physical Sciences Complex, Prince Frederick, Zupnik and Cypress are © OpenStreetMap contributors (ODbL). Barns, sheds, plant buildings and chapter houses are left out.
- **Codes**: ATL, IRB, EAF, TMH, ZUP, BMS and PSC appear in the Schedule of Classes but not in umd.io's map data. They were matched by name to the only fitting building in the inventory, not read from an official code list. RGC and SEN are unmatched because it wasn't clear; TBA isn't a place, and DC, BLD3 and BLD4 appear to be off campus (not confirmed).
- **Updating**: edit the JSON by hand when a building opens or is renamed. Keep old names in `aliases`, since organizers still use them. A test checks IDs, codes and coordinates.
- **Markers** show the building code, because names only fit when zoomed in. One kind is shown at a time by default; all 152 overlap at campus scale.
- **Events**: `CampusBuilding.matching(location:)` reads the organizer's free text ("Baltimore Room, Stamp"). A match opens this map, anything else still opens an Apple Maps search. A bare code needs a room number, since KEY or CAR can be ordinary words. See [[event-planning]].
- **Classes**: My Classes shows the buildings of the sections saved in [[class-schedule]].
- **Directions** open Apple Maps, which asks for the location itself. The app needs no location permission, so the map doesn't show where you are.
