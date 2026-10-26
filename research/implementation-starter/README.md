# WAQAR foundation logic — compiled Swift starter for Claude Code

This is **not the finished iOS app**, nor a replacement for Xcode/SwiftUI tests.
It is compile-tested standalone Foundation code with real owner-approved notification JSON and offline logic.

## Run from this folder on a Mac with Swift or Xcode command-line tools

```sh
swiftc WaqarNotificationRenderer.swift WaqarDailyState.swift WaqarImplementationTests.swift -o /tmp/waqar-logic-tests
/tmp/waqar-logic-tests ../..

swiftc ../starter-code/MP3QuranCatalogModels.swift MP3QuranCatalogRepository.swift -emit-library -o /tmp/libWaqarCatalog.so

swiftc ../starter-code/MP3QuranCatalogModels.swift ../starter-code/MP3QuranCatalogModelTests.swift -o /tmp/waqar-catalog-tests
/tmp/waqar-catalog-tests ../starter-code/catalog_fixture.json
```

## Copy into app (adapt to Xcode project)
- `WaqarNotificationRenderer.swift` + `config/WAQAR_NOTIFICATION_COPY_AR.json`: retain exact approved texts. Ship the JSON as a bundle resource. Render from localized verified variables; schedule separately.
- `WaqarDailyState.swift`: daily adhkar counters (history retained), user-confirmed khatma, performed-only prayer log, reading position model. **Wire into persistent SwiftData/SQLite/CloudKit only after deciding schema migrations.** iCloud should be optional.
- `MP3QuranCatalogRepository.swift` + `../starter-code/MP3QuranCatalogModels.swift`: real async URLSession catalog fetch and locally cached fallback. Actual URL playback/download requires validation of the correct selected Hafs `moshaf`, provider filename pattern and content permissions, and runtime testing. Do NOT auto-match Omar to a different reader.

## Not yet implemented
- No Xcode app/project, SwiftUI views, actual AVPlayer/download manager or notification scheduler.
- No Quran texts, tafsir, adhkar or adhan MP3 have been imported, because source/version/reuse checks are still open.
- No API live integration test occurred (sandbox has no external network access); implement device tests before release.
- Adhan source rights for Nasser Al-Qatami and Yasser Al-Dosari remain **uncleared**. Do not ship them from Islamweb.


## Addendum — rights gate and location policy
Run all tests in one command: `./run_swift_checks.sh`.
- `WaqarAudioRightsGate.swift`: denies audio playback/download/bundling until explicit permission evidence for that particular use is present. The tests use **synthetic examples only**, not real audio.
- `WaqarLocationDecision.swift`: Foundation-only logic for While Using/Always/manual location decision; native CoreLocation authorization and true background behavior still require iOS integration.
- `WaqarAudioAndLocationTests.swift`: permission-specific/negative test cases and location policy.
- `CONTENT_INTEGRATION_REQUIREMENTS_AR.md`: integration criteria for Quran, audio, adhan, travel.
No audio files, third-party Quran text data, or iPhone build are embedded in this delivery.
