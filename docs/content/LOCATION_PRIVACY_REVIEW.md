# Location and privacy review (Phase 06)

Covers `App/Services/WaqarLocationDriver.swift`, `WaqarSession.swift`, and in WaqarPrayerCore
`TravelPolicy.swift` and `PlaceResolution.swift`.

**Status:** implemented. Package and Simulator tests are written but **NOT RUN** (macOS CI pending: Actions quota
exhausted). Real background and travel behaviour needs **device testing**.

## Permission flow

| Step | Behaviour | Evidence |
|---|---|---|
| First launch | Home opens immediately. A small, dismissible sheet offers: while in use; travel updates (Always); manual city; not now. No prompt appears before a tap. | UI tests `testFirstLaunchLocationChoiceIsDismissibleWithoutPermissionPrompt`, `testLocationDenialOffersSettingsWithoutRepeatedPrompts` |
| While in use | `requestWhenInUseAuthorization` only when iOS has never asked. Then one `requestLocation()` per foreground, at most every 5 minutes; no continuous GPS. | driver + session code |
| Always | Asked in stages (While Using first, then one upgrade request). Significant-change monitoring starts only with Always and in automatic mode. The UI says iOS does not guarantee immediate or continuous updates. | driver code; settings and sheet wording |
| Denied or restricted | No further prompts. The app explains, keeps any last valid place, and offers **iOS Settings** and **manual city**. | UI test (denial, then no re-prompt) |
| Manual city | Kept while travelling (`WaqarLocationPolicy` → `ignoreManualMode`). Fixes and significant-change monitoring stop until the user picks "use my location". | package tests `testLocationManualModeWins`; `driver.automaticMode` |

## Accuracy and battery

- **Accuracy:** `kCLLocationAccuracyKilometer`, city level, enough for prayer times.
- **Fixes:** one-shot `requestLocation()` only, with `pausesLocationUpdatesAutomatically`.
- **Recalculation:** only when the policy accepts a fix. It must be fresh (≤ 15 min), accurate (≤ 5 km), and either a
  first fix, ≥ 10 km away, or in a different time zone. Smaller moves are ignored.
- **Countdown:** no polling timers. The session wakes once, at the next prayer or local midnight, whichever comes first.

## Time zone of a GPS location (never the device's zone)

`WaqarTimeZoneResolver`:

1. **Apple reverse geocoder:** `CLPlacemark.timeZone`, `isoCountryCode`, `locality`. Needs a network.
2. **Offline fallback:** the nearest bundled city within **75 km** lends its IANA zone and country. Its name is used
   only within **15 km**; otherwise the name is unknown and notifications use the approved fallback (decision D5).
3. **Otherwise unavailable:** no times are shown and the user is asked to choose a city.

**Known limit:** within 75 km of a time-zone border, the nearest bundled city can be on the other side. Saudi Arabia
and each GCC state use a single zone, so the fallback can only go wrong at an international border. It applies only
offline, and the geocoder result replaces it on the next online fix. The settings screen discloses the source
("المنطقة الزمنية من أقرب مدينة").

## What is stored

| Data | Where | Precision / retention |
|---|---|---|
| Last GPS place (coordinates, zone, country, name, source, time) | `UserDefaults` `waqar.location.lastPlace` | **One record**, rounded to 0.01° (about 1 km); replaced on each accepted fix; removed when a manual city is chosen. **No history.** |
| Location mode / manual city ID | `UserDefaults` `waqar.location.mode` | GeoNames ID only |
| Calculation settings, iqama rules, reminder options, fasting days | `UserDefaults` | Past fasting days are dropped on each change |
| Widget snapshot | App Group defaults | City name and times only, no coordinates |

**Never:**

- coordinates logged, sent to a server, or kept as a history;
- background location mode in `Info.plist` (significant-change monitoring needs none);
- any analytics or account.

**Network use:**

- Apple's reverse geocoder;
- optional links the user taps.

## Device checks still required

- **Travel:** a real trip across a time zone with Always, then app relaunch.
- **Significant changes:** the app is woken in the background and notifications are rescheduled (iOS decides when).
- **Offline fallback:** airplane mode at a new city.
- **Denial and re-grant:** in iOS Settings, then return to the app.
