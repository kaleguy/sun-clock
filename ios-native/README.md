# Sun Moon Day — native iOS app (v2)

A SwiftUI rewrite of the Capacitor/React app in `../src`. Same bundle ID
(`com.kaleguy.sunclock`) and team, so it ships as an update to the existing
App Store listing rather than a new app.

| | v1 (Capacitor) | v2 (this) |
|---|---|---|
| UI | React + SVG in a WKWebView | SwiftUI `Canvas` |
| Deployment target | iOS 15 | iOS 17 |
| Version / build | 1.2.16 / 80 | 2.0.0 / 100 |
| Weather icons | inlined Lucide paths | SF Symbols |
| Times | hard-coded `h:mm am/pm` | the reader's 12/24-hour setting |
| Settings | `localStorage` | `@AppStorage` |

## Build

```sh
open ios-native/SunMoonDay.xcodeproj
```

or from the command line:

```sh
cd ios-native
xcodebuild -project SunMoonDay.xcodeproj -scheme SunMoonDay \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' build
```

The target uses an Xcode synchronized file group: anything added under
`SunMoonDay/` is picked up without editing the project file.

## Layout

```
SunMoonDay/
  SunMoonDayApp.swift      @main
  ContentView.swift        screen layout, clock tick, sheet routing
  Astronomy/
    Astronomy.swift        sun times, moon times, moon phase, orbit angle
    SeasonInfo.swift       seasons, equinox/solstice dates, year progress
  Models/
    City.swift             the 50 cities
    AppSettings.swift      background mode, storage keys
  Rendering/
    Geometry.swift         dial constants + SVG-style baseline text
    SkyColor.swift         day/night gradient and derived label colours
    StarField.swift        seeded star layout
    MoonRenderer.swift     phase terminator, craters, maria
    TimeFormatting.swift   locale-aware clock strings
  Views/
    EarthDialView.swift    24-hour dial + moon phase orbit
    OrbitView.swift        Sun, Earth's orbit, season labels, stars
    SheetChrome.swift      shared sheet styling and rows
    DayInfoSheet.swift  SeasonInfoSheet.swift  AboutSheet.swift  WeatherSheet.swift
  Services/
    WeatherService.swift   NOAA/NWS forecast (US locations only)
```

`Rendering/Geometry.swift` keeps the web version's 800×800 SVG units, so the
layout constants in `SunClock.tsx` carry over unchanged and the two renderers
can be compared side by side.

## Known carry-overs from v1

These are faithful ports of the web app's approximations, not new bugs, but
they are the obvious things to fix in a native v2:

- **Sunrise/sunset ignore longitude and time zone.** `Astronomy.sunTimes`
  derives times from latitude and day-of-year alone, so a city's times are off
  by its offset from its time zone's central meridian plus the equation of time
  — several minutes for most cities, more for wide zones.
- **Moonrise/moonset are computed in UT**, not the city's local time, and use a
  single-term lunar longitude.
- **Cities are a fixed list**; there is no "current location".

## Not carried over

- PostHog analytics (`posthog-js` in the web app). Add `posthog-ios` via SPM if
  you want v2 to keep reporting.
- The desktop single-SVG layout, which only mattered on the web.
- Landscape on iPhone: the stacked layout needs the height, so iPhone is
  portrait-only. iPad allows all orientations.
