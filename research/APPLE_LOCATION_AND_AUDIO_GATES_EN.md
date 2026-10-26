# WAQAR iOS implementation gates (Apple documentation, checked 2026-10-26)

## Foreground launch and Core Location
- Show approved Home immediately; no multi-page onboarding. A small first-run permission explainer may appear as an overlay *after* Home is visible. Provide a manual-city fallback if declined.
- Request While Using initially via Core Location in a user-understandable context. Offer Always as a separate opt-in, as Apple can issue a second system prompt and may grant provisional access first. Never present a custom UI claiming it can force OS permission choices.
- With While Using, refresh location on app foreground and when user explicitly asks; compute prayer times using actual coordinates/time zone after meaningful city movement and reschedule pending notifications.
- With Always, use significant-change/visit monitoring where practical, not permanent high-accuracy GPS. Background deliveries and app launches are system-dependent; never guarantee instantaneous location/notification rescheduling while terminated.
- Include `NSLocationWhenInUseUsageDescription`, `NSLocationAlwaysAndWhenInUseUsageDescription` and relevant capabilities/usages as Apple requires for deployed iOS target. Avoid collecting/storing historical movement. Test denial, Allow Once, Approximate Location, Always upgrade, revoked permissions, timezone crossings and stale GPS.
- Docs: https://developer.apple.com/documentation/CoreLocation/requesting-authorization-to-use-location-services ; https://developer.apple.com/documentation/corelocation/cllocationmanager/requestalwaysauthorization%28%29 .

## Notification sound and full adhan
- Local scheduled notifications: supported system sound or **cleared** alert audio already on-device (`Library/Sounds`, shared container `Library/Sounds`, or app bundle).
- File encoded correctly as CAF/WAV/AIFF with supported codec; custom sound must be strictly <30 seconds. Longer files fall back to the default system sound.
- Do not promise full automatically-started adhan playback if user is not inside the app. A full cleared adhan may play after the user intentionally starts it inside the app with appropriate audio session handling.
- For selected Nasser Al-Qatami and Yasser Al-Dosari adhan sources, **no approved sound bytes are included**: use default iOS alert tone until audio rights are secured; do not show unusable player controls as if available.
- Docs: https://developer.apple.com/documentation/usernotifications/unnotificationsound .

## Content rights release gate
- Source availability is not the same as permission for bundling/redistribution/edits.
- No unlicensed media should be included in the App target membership, cache seed, CDN mirror, test distribution or production bundle.
- Maintain a rights ledger with: exact recording/version, rightsholder, evidence of permission, scope (bundled, streaming, offline downloading, edits), attribution and review date.
- Include audio streaming only when rights scope permits. Never use an Anghami/YouTube/Spotify stream as a raw MP3 source.
