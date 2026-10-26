# WAQAR Phase 08: Xcode starter integration handoff

Do NOT redo the approved UI design. This bundle now includes an actual SwiftUI iPhone app SOURCE scaffold + XcodeGen project specification, 5 tabs, 10 WidgetKit configurations, first-use location choice, prayers performed-only tracker, and user-confirmed khatma persistence.

Paths: `progressive/phase-08/WaqarXcodeStarter`; new pure Swift UI presentation package: `progressive/phase-08/WaqarPresentationCore`.

In macOS Xcode: run generate_project.sh, resolve SPM packages, compile immediately, fix any iOS compilation errors, then test on Simulator and physical iPhone. **This bundle has only been syntax-parsed and its non-UI package unit-tested on Linux.** XcodeGen was unavailable in the build environment, so no .xcodeproj was generated and the app itself is not build-verified. Never claim it's App Store ready based on Linux tests.

Priorities after opening Xcode:
1. Fix SwiftUI, WidgetKit, and official Adhan Swift integration compile warnings/errors; add UI snapshots.
2. Set real Bundle ID, Team, App Groups entitlement in BOTH app and Widgets, and matching `WaqarWidgetStorage.appGroup`. Validate 10 widget families using actual sample runtime data from the app; do not show fake prayer times.
3. Validate Saudi prayer calculations against source-documented official timetables across representative cities; local manual city override and secure last-known-city caching are outstanding.
4. Properly persist and schedule notification preferences incl. manual iqama, opt-in daily Quran, Friday and verified fasting days. Preserve 10 approved notification copies exactly.
5. Import only official verified Quran exports (Phase 05 importer); connect actual reader and its reading position without fabricating verses. Verify licensing, total 6236 verses/604 pages, rendering and accessibility.
6. Clear and import full Hisnul Muslim adhkar data legally and with textual/repetition verification before revealing body text/counters; block publication until approval.
7. Integrate AVPlayer, selected reciter roster and offline library with track/scope-specific rights approval; correct background audio handling and encrypted/state-safe downloads on device.
8. Complete qibla, calendar, Ramadan, mosque locations, watch if scoped later, accessibility RTL/Dynamic Type/dark mode, app privacy, TestFlight, App Store screenshots.

The supplied procedural skyline is a coding placeholder echoing the APPROVED composition and palette; replace/refine only to match reference image, not to alter the decided layout. For privacy, don't log precise coordinates or send Quran/adhkar progress off-device. Avoid invented prayer times, verses, adhkar, audio licenses or user approvals.
