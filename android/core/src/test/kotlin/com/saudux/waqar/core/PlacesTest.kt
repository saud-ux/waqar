package com.saudux.waqar.core

import java.io.File
import java.time.Instant
import java.time.ZoneId
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull
import kotlin.test.assertTrue

class PlacesTest {
    private val cities = File(System.getProperty("waqar.ios"), "phase-08/WaqarXcodeStarter/App/Resources/Cities")
    private val bundled by lazy { CityCatalog.parse(File(cities, "waqar_cities.json").readText()) }
    private val now = Instant.parse("2026-01-15T12:00:00Z")

    private fun city(id: Int, ar: String, cc: String = "SA", tz: String = "Asia/Riyadh", region: String = "", population: Int = 0) =
        City(id, ar, "City $id", cc, "", cc, region, "", 24.0, 46.0, tz, population)

    private fun resolve(vararg near: NearbyCity, zone: String? = null, device: String? = null) =
        TimeZoneResolver.resolve(24.0, 46.0, zone, null, null, near.toList(), device?.let(ZoneId::of), now)

    @Test fun foldingRules() {
        val key = SearchNormalizer::key
        assertEquals(key("أبها"), key("ابها")); assertEquals(key("إربد"), key("اربد")); assertEquals(key("جدة"), key("جده"))
        assertEquals("مكه المكرمه", key("مكة المكرمة")); assertEquals("بريده", key("بُرَيدَة")); assertEquals("الرياض", key("الرياـــض"))
        assertEquals(key("مصطفى"), key("مصطفي")); assertEquals(key("ٱلمدينة"), key("المدينة"))
        assertEquals("abha", key("Abhā")); assertEquals("حفر الباطن", key("حفر الباطن\u200E"))
    }

    @Test fun bundledCitiesAndSearch() {
        assertTrue(bundled.cities.size >= 3000); assertEquals(0, bundled.rejectedCount)
        assertEquals(setOf("SA"), bundled.cities.map { it.countryCode }.toSet())
        for ((query, id) in mapOf("الرياض" to 108410, "جده" to 105343, "مكه" to 104515, "Riyadh" to 108410, "المدينة المنورة" to 109223,
            "مكة المكرمة" to 104515, "Al Jawf" to 102527)) assertEquals(id, bundled.search(query).first().id, query)
        assertNull(bundled.city(101760)); assertTrue(bundled.search("لندن").isEmpty())
        val jouf = bundled.search("الجوف", 60).map { it.id }
        assertEquals(102527, jouf.first()); assertTrue(jouf.take(20).containsAll(listOf(108648, 101631, 400461)))
        assertEquals(109435, bundled.search("الجبيل").first { it.nameArabic == "الجبيل" }.id)
    }

    @Test fun otherBundledCatalogsParse() {
        for (name in listOf("waqar_location_only_cities.json", "waqar_location_only_uk_cities.json"))
            assertTrue(CityCatalog.parse(File(cities, name).readText()).cities.size > 100, name)
        assertFailsWith<IllegalArgumentException> { CityCatalog.parse("{}") }
    }

    @Test fun zoneIsNeverGuessedNearABorderOrTakenFromTheDevice() {
        val unknown = PlaceResolution.Unavailable(PlaceResolution.Reason.TIME_ZONE_UNKNOWN)
        val ambiguous = PlaceResolution.Unavailable(PlaceResolution.Reason.TIME_ZONE_AMBIGUOUS)
        val saudi = city(1, "شيبة"); val emirati = city(2, "مدينة زايد", "AE", "Asia/Dubai")
        assertEquals(unknown, resolve(NearbyCity(saudi, 600.0), device = "Asia/Riyadh"))
        assertEquals(ambiguous, resolve(NearbyCity(saudi, 60.0), NearbyCity(emirati, 120.0)))
        assertEquals(ambiguous, resolve(NearbyCity(saudi, 3.0), device = "Asia/Dubai"))
        val inTown = (resolve(NearbyCity(saudi, 10.0), NearbyCity(emirati, 140.0), device = "Asia/Kuwait") as PlaceResolution.Resolved).place
        assertEquals("Asia/Riyadh", inTown.zoneId); assertEquals("شيبة", inTown.cityName)
        val between = (resolve(NearbyCity(saudi, 25.0), NearbyCity(city(3, "الوفرة", "KW", "Asia/Kuwait"), 40.0)) as PlaceResolution.Resolved).place
        assertNull(between.countryCode); assertNull(between.cityName)
        assertTrue(!TimeZoneResolver.sameClock(ZoneId.of("America/Phoenix"), ZoneId.of("America/Denver"), now))
    }

    @Test fun storedGpsPlaceIsRounded() {
        val gps = ResolvedPlace(24.713612, 46.675296, "Asia/Riyadh", "SA", null, PlaceSource.GEOCODER, 0)
        assertEquals(24.71 to 46.68, gps.roundedForStorage().let { it.latitude to it.longitude })
        val manual = ResolvedPlace.manual(bundled.city(108410)!!, now); assertEquals(manual, manual.roundedForStorage())
    }

    @Test fun methodPolicy() {
        fun auto(cc: String?) = MethodPolicy.resolve(cc, CalcSettings())
        assertEquals(MethodResolution.Resolved(CalcMethod.UMM_AL_QURA, MethodResolution.Source.SAUDI_DEFAULT), auto("sa"))
        assertEquals(MethodResolution.Resolved(CalcMethod.MOROCCO, MethodResolution.Source.MOROCCO_DEFAULT), auto("MA"))
        assertEquals(MethodResolution.Resolved(CalcMethod.MOONSIGHTING_COMMITTEE, MethodResolution.Source.UK_DEFAULT), auto("GB"))
        assertEquals(MethodResolution.NeedsUserChoice(CalcMethod.DUBAI), auto("AE")); assertEquals(MethodResolution.NeedsUserChoice(null), auto(null))
        assertEquals(MethodResolution.Resolved(CalcMethod.EGYPTIAN, MethodResolution.Source.USER_CHOICE), MethodPolicy.resolve("SA", CalcSettings(CalcMethod.EGYPTIAN)))
    }
}
