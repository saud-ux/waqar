# Notification scheduling test matrix (Phase 06)

The planner is `WaqarNoticePlanner` (`progressive/phase-07/Sources/WaqarPrayerCore/NotificationPlan.swift`) and the iOS
adapter is `App/Services/WaqarLocalNotificationAdapter.swift`. The ten templates come from the protected
`config/WAQAR_NOTIFICATION_COPY_AR.json` and are never edited.

The status legend is the same as in [PRAYER_CALCULATION_TEST_MATRIX.md](PRAYER_CALCULATION_TEST_MATRIX.md). Every Swift
test below is **WRITTEN, NOT RUN** (macOS CI pending) unless marked otherwise.

| Requirement | Test(s) |
|---|---|
| All ten templates rendered verbatim (D6 digits only in dynamic values) | U `NotificationCopyOnDeviceTests.testEveryKindMatchesApprovedTemplateExactly` (expected values updated to `١٠ دقائق` and `٢٩٣`); P `testDynamicValuesUseArabicIndicDigitsWithoutTouchingIdentifiers` |
| Template files unchanged | `scripts/check_repo_hygiene.py`: **LOCAL PASS** (15/15) |
| Iqama copy exact, never "حسب إعداداتك" | U `testIqamaCopyIsExactAndHasNoSettingsWording`; P `testPlannerUsesIqamaRulesBeforeLegacyOffsetsWithExactCopy` |
| Iqama: user-entered only; offset 1–180 min; fixed time after that day's adhan, ≤ 3 h; DST-safe | P `testIqamaOffsetAndFixedTimeRules`, `testFixedIqamaUsesThePrayerLocationsZoneAcrossDaylightSaving`, `testIqamaManualOffsetOnly`, `testIqamaRejectsBadOffset` |
| Iqama settings persist, can be deleted | UI `testIqamaSettingPersistsAcrossRelaunch` |
| F1: real OS permission, re-read on every activation | U `testNotificationStatusesMapToTheRealPermission`; UI `testNotificationSettingsShowTheRealPermissionState`; session calls `refreshNotificationAuthorization()` on launch and on `.active` |
| F2: the first grant enables adhan only; saved choices kept; nothing before permission | P `testOnlyAdhanIsEnabledAfterTheFirstGrantAndUserChoicesAreKept`; UI (adhan off before permission) |
| No permission or revoked → nothing scheduled, pending WAQAR requests removed | P `testRevokedPermissionPlansNothing`, `testOSPermissionDeniedNoNotifications`; adapter removes owned requests before checking permission |
| No verified schedule → nothing scheduled | P `testRevokedPermissionPlansNothing` (empty days); the session removes pending requests when `days` is empty |
| Unknown city: approved D5 fallbacks (adhan and iftar) | P `testUnknownCityGraceful`, `testIftarUnknownCityFallbackAndOnlyOnChosenFastingDays` |
| Named city | P `testAdhanCopyCityAndCount`, `testChangingCityReplacesNoticesUnderTheSameIdentifiers` |
| Deterministic IDs, duplicate prevention, replacement | P `testIDsDeterministicAndUnique`, `testChangingCityReplacesNoticesUnderTheSameIdentifiers` |
| Pending limit (48, below iOS's 64) and earliest-first | P `testLimitToFortyEightEarliest`; U `testPlanStaysBelowPendingLimitWithUniqueOwnedIdentifiers` |
| Replan after a preference, location, zone or day change, and on relaunch | Session code (debounced `scheduleReschedule()`); manual check on device |
| Last third = Maghrib → next day's Fajr; DST; missing next day; never across two places | P `testLastThirdUsesMaghribToTheNextDaysFajr`, `testLastThirdAcrossTheDaylightSavingEnd`, `testImplausibleOrMissingNightIsNotScheduled`, `testLastThirdMustHaveNextDayFajr` |
| Iftar only on user-chosen fasting days, never every day | P `testIftarRequiresExplicitVerifiedDate`, `testIftarUnknownCityFallbackAndOnlyOnChosenFastingDays` |
| Friday and daily Quran only with a user-set time | P `testFridayOnlyOnFriday`, `testQuranNoMadeUpHour` |
| Adhan sound | System sound only; no recording bundled (licence pending). Documented in the UI |
| Delivery timing, background replans, sound | **DEVICE** (simulator delivery is not proof) |
