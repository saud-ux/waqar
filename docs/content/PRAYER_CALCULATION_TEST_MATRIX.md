# Prayer calculation test matrix (Phase 06)

**Status legend:**
- **LOCAL PASS:** ran on the Windows build machine.
- **WRITTEN, NOT RUN:** Swift test; needs macOS CI, pending because the Actions quota is exhausted.
- **DEVICE:** needs a real iPhone.

**Test locations:**
- `P` = package test (`progressive/phase-07/Tests/WaqarPrayerCoreTests/Phase06CoreTests.swift`, `WaqarPrayerCoreTests.swift`)
- `U` = iOS unit test (`AppTests/UmmAlQuraOfficialTimetableTests.swift`, `Phase06OnDeviceTests.swift`, `PrayerCalculationOnDeviceTests.swift`)
- `UI` = Simulator UI test (`AppUITests/WaqarUITests.swift`)

| Requirement | Test(s) | Status |
|---|---|---|
| Umm al-Qura vs **official KACST tables** (8 cities, 4 seasons, 976 days, incl. Ramadan) | U `testAdapterMatchesTheOfficialTablesWithinOneMinute` (≤ 2 min each, ≥ 99% within ±1). The Python port of the same algorithm (`compare_umq_reference.py`) gives 5,851 of 5,856 within ±1, max −2. | Python: **LOCAL PASS**. Swift: WRITTEN, NOT RUN |
| Precautionary rounding (entries up, sunrise down) | U whole-minute test; comparison above | Python: LOCAL PASS. Swift: NOT RUN |
| Ramadan Isha (+30 min) follows the Umm al-Qura month | U `testUmmAlQuraRamadanIshaFollowsTheUmmAlQuraCalendar`, `testIOSUmmAlQuraCalendarAgreesWithTheOfficialRamadanDates`; official table shows Maghrib + 120 for all 152 Ramadan days | Data: LOCAL PASS. Swift: NOT RUN |
| Saudi default = Umm al-Qura; no silent default elsewhere; user override | P `testSaudiArabiaDefaultsToUmmAlQura`, `testOutsideSaudiArabiaNoMethodIsAppliedWithoutTheUsersChoice`, `testUserChoiceWinsEverywhereIncludingSaudiArabia` | NOT RUN |
| Every offered method computes an ordered day | U `testEveryOfferedMethodComputesAnOrderedDay` | NOT RUN |
| Asr Hanafi vs standard | U `testHanafiAsrIsLaterThanStandard` | NOT RUN |
| High latitude disclosed, not silently treated as normal | U `testLondonInJuneIsFlaggedAsDependingOnTheHighLatitudeRule`, `testSaudiCitiesAreNotHighLatitudeApproximations` | NOT RUN |
| Polar day/night: no fabricated times | U `testPolarDayProducesNoTimesInsteadOfInventedOnes` | NOT RUN |
| Invalid coordinates rejected | P `testInvalidCoordinates`; U `testInvalidCoordinatesAreRejected`; P resolver `invalidCoordinates` | NOT RUN |
| Location's zone, never the device's | U `testThePrayerLocationsZoneIsUsedNotTheDevices`; P `testTodayIsJudgedInThePrayerLocationsZoneNotTheDevices`, `testOfflineNearestCityLendsItsZoneAndNameOnlyWhenClose` | NOT RUN |
| Daylight saving (start and end) | U `testDaylightSavingDayInNewYork`; P `testFixedIqamaUsesThePrayerLocationsZoneAcrossDaylightSaving`, `testLastThirdAcrossTheDaylightSavingEnd`, `testLocalDaysAcrossTheDateLineAndDaylightSaving` | NOT RUN |
| Date line (UTC+14 / UTC−11) | P `testLocalDaysAcrossTheDateLineAndDaylightSaving` | NOT RUN |
| Local midnight, next prayer across midnight, stale schedule | P `testTodayIsJudgedInThePrayerLocationsZoneNotTheDevices`, `testNextPrayerCrossesMidnightToTomorrowsFajr` | NOT RUN |
| Days built in the wrong zone are rejected | P `testDayTimesMustBelongToTheirOwnLocalDay`, `testDayRejectsWrongDate` | NOT RUN |
| Travel: time-zone change triggers recalculation; small moves don't; manual city kept | P `testLocationTimeZoneChangedEvenSmallDistance`, `testLocationSmallChange`, `testLocationManualModeWins` | NOT RUN |
| Prayer performed: 5 prayers only, per local day, correction, relaunch | UI `testPerformedPrayerPersistsAcrossRelaunch`; package phase-02 tracker tests | NOT RUN |
| Times refresh on city selection; countdown shown | UI `testManualCityOfflineSearchShowsTimesAndSurvivesRelaunch` | NOT RUN |
| Real travel across zones, background wake-ups | DEVICE | DEVICE |
