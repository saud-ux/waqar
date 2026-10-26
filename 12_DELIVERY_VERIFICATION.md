# Handoff verification and implementation checklist

- [ ] Read and visually inspect all priority files listed in `10_VISUAL_BUILD_MAP_AR.md`.
- [ ] Build the native SwiftUI project with an iPhone target and correct Arabic RTL layout.
- [ ] Add the selected `C Light` icon via `AppIcon.appiconset` **without other candidates**.
- [ ] Implement approved Home composition, no screenshot-as-view substitution.
- [ ] Implement Quran/Adhkar screens and link to licensed, verified content rather than image text.
- [ ] Build Prayer + Qibla and Qibla accuracy/fallback handling.
- [ ] Build WidgetKit extension with 4 small + 2 medium + 1 large + 3 lockscreen formats, respecting OS update budgets.
- [ ] Implement Hijri, Ramadan, nearby mosques with correct data/no-data states and permissions.
- [ ] Unit tests: date rollover, prayer calculation against independent references, bearings, progress and deep links.
- [ ] Run `xcodebuild` or Xcode Build/Test on macOS; include terminal output/CI artifact, not a claim.
- [ ] Test real iPhone (heading sensors, notifications, widget reload behavior), including offline.
- [ ] Check legal/source rights, privacy disclosures, name clearance, and app store readiness before publishing.
