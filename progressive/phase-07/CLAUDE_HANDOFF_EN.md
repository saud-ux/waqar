# WAQAR PHASE 07 — CLAUDE CODE HANDOFF

Current deliverable: pure Swift package `WaqarPrayerCore` with real XCTest unit coverage on Linux. It creates correctly localized prayer/adhan/iqama/adhkar/Quran/iftar/Friday/last-third *notification plans*, travel policy and validated prayer-day models. It does NOT claim an Xcode-built iOS app nor validated astronomical prayer times.

## Integration order
1. Read owner decisions: `13_OWNER_APPROVED_DECISIONS_AR.md`, `14_APPROVED_NOTIFICATIONS_AR.md`, `config/WAQAR_NOTIFICATION_COPY_AR.json`.
2. Run `bash progressive/run_phase_07_checks.sh`. Never change prior phase approved visuals, reciters or notification copy.
3. Add local Swift Package `progressive/phase-07` to the Xcode target. Add upstream `Adhan` Swift Package (`https://github.com/batoulapps/adhan-swift.git`, MIT) and integrate `iOS/WaqarAdhanSwiftAdapter.swift`; compile in Xcode and verify regional timetables before release.
4. Integrate `WaqarLocationDriver` into SwiftUI after the home screen appears. UI choices: "دائمًا" and "أثناء الاستخدام"; only permission prompts approved by the OS. Manual city fallback, user opt-out and denial must always work; do NOT assume guaranteed background delivery.
5. Reverse-geocode into accurate city and time-zone identifier and persist last known verified location; reconcile on app foreground and significant background events. Do not persist exact location if not required.
6. Integrate `WaqarLocalNotificationAdapter`; request OS notification consent from user action, honor category toggles, permit only user-defined iqama times, replace own pending requests after timezone/city/event changes, and never overwrite other pending requests. De-dupe stable ids. Use 48-event rolling horizon and refresh on next appropriate opportunity; avoid promise of indefinite coverage.
7. In Ramadan, use a verified Umm Al-Qura Hijri calendar source for the extra 30 minutes Isha adjustment; test against official published prayer tables. Only schedule iftar if verified and opted-in.
8. Test travel, TimeZone/DST edge cases, 24-hour clock changes, Always downgrade, When-in-Use only, denial, manual city, duplicate scheduling, silent notification settings, test flights on physical device, and the day after no opening.
9. Core designs and C Light icon must remain exact. Do not claim all phase-6 audio issues resolved; previous device and licensing gates remain open.

## Dependencies / release blockers
- Adhan astronomical adapter and all iOS adapters: NOT compiled here (Linux). Compile in Xcode.
- Apple notification delivery and background location reliability: device QA pending; do not promise real-time changes during all travel.
- Daily location-wide official timing validation and Ramadan offsets require documented comparison.
- 64 pending iOS notification limit; planner uses only 48, but this does not guarantee refresh if the app is never opened.
