package com.saudux.waqar.core

import java.time.Duration
import java.time.LocalDate
import java.time.ZoneId
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlinx.serialization.json.Json

/** D243 `prayer_offsets`, `umrah_points`, `quick_cities`, `extra_cities`, `colors` and `panel_widget`. */
class PanelPlacesTest {
    private fun json(text: String) = Json.parseToJsonElement(text)

    @AfterTest fun ownPoints() = Haram.use(emptyMap())

    @Test fun offsetsAreWholeMinutesWithinThree() {
        val o = PanelPrayerOffsets.parse(json("""{"fajr": 2, "sunrise": -1, "dhuhr": 4, "asr": 1.5, "maghrib": "2", "isha": -3}"""))
        assertEquals(mapOf(Prayer.FAJR to 2, Prayer.ISHA to -3), o.prayers)
        assertEquals(-1, o.sunrise)
        for (bad in listOf("null", "[]", "3", "{}")) assertTrue(PanelPrayerOffsets.parse(json(bad)).isEmpty, bad)
        assertTrue(PanelPrayerOffsets.parse(null).isEmpty)
    }

    @Test fun offsetsMoveTheCalculatedTimes() {
        val riyadh = GeoPoint(24.7136, 46.6753)
        val date = LocalDate.parse("2026-10-29")
        val zone = ZoneId.of("Asia/Riyadh")
        val own = assertNotNull(PrayerCalculator().calculate(riyadh, date, zone, null, CalcMethod.UMM_AL_QURA)).day
        val offsets = PanelPrayerOffsets.parse(json("""{"fajr": 2, "sunrise": -1, "isha": -3}"""))
        val moved = assertNotNull(PrayerCalculator(offsets = { offsets }).calculate(riyadh, date, zone, null, CalcMethod.UMM_AL_QURA)).day
        assertEquals(Duration.ofMinutes(2), Duration.between(own.time(Prayer.FAJR), moved.time(Prayer.FAJR)))
        assertEquals(Duration.ofMinutes(-1), Duration.between(own.sunrise!!, moved.sunrise!!))
        assertEquals(Duration.ofMinutes(-3), Duration.between(own.time(Prayer.ISHA), moved.time(Prayer.ISHA)))
        assertEquals(own.time(Prayer.DHUHR), moved.time(Prayer.DHUHR))
    }

    @Test fun umrahPointsMoveFiveMetresAtMost() {
        val (lat, lon) = Haram.OWN_POINTS.getValue("safa")
        val near = lat + 3.0 / 110_748
        val far = lat + 20.0 / 110_748
        val points = PanelUmrahPoints.parse(json("""{"safa": {"lat": $near, "lon": $lon}, "marwa": {"lat": 21.5, "lon": 39.8},
            "green_light": {"lat": "21.4", "lon": 39.8}, "kaaba": {"lat": 1, "lon": 2}}"""))
        assertEquals(mapOf("safa" to (near to lon)), points)
        assertTrue(PanelUmrahPoints.parse(json("""{"safa": {"lat": $far, "lon": $lon}}""")).isEmpty())
        val length = Haram.SAI_LENGTH
        Haram.use(points)
        assertNotEquals(length, Haram.SAI_LENGTH)
        assertEquals(length, Haram.SAI_LENGTH, 5.0)
        Haram.use(emptyMap())
        assertEquals(length, Haram.SAI_LENGTH)
    }

    private val riyadh = City(108410, "الرياض", "Riyadh", "SA", "السعودية", "Saudi Arabia", "", "", 24.7, 46.7, "Asia/Riyadh", 7_000_000)
    private val makkah = City(104515, "مكة", "Makkah", "SA", "السعودية", "Saudi Arabia", "", "", 21.4, 39.8, "Asia/Riyadh", 2_000_000)
    private val catalog = CityCatalog(listOf(riyadh, makkah))

    @Test fun addedCitiesJoinTheList() {
        val extra = PanelCities.extra(json("""[
            {"id": "x-neom", "name_ar": "نيوم", "name_en": "NEOM", "country": "SA", "lat": 28.0, "lon": 35.2, "zone": "Asia/Riyadh"},
            {"id": "x-bad-zone", "name_ar": "x", "name_en": "x", "country": "SA", "lat": 1, "lon": 1, "zone": "Mars/Base"},
            {"id": "x-far", "name_ar": "x", "name_en": "x", "country": "SA", "lat": 91, "lon": 1, "zone": "Asia/Riyadh"},
            {"id": "neom", "name_ar": "x", "name_en": "x", "country": "SA", "lat": 1, "lon": 1, "zone": "Asia/Riyadh"},
            {"id": "x-neom", "name_ar": "نيوم ٢", "name_en": "NEOM 2", "country": "SA", "lat": 28.0, "lon": 35.2, "zone": "Asia/Riyadh"}]"""),
            catalog::countryNames)
        val neom = extra.single()
        assertEquals(PanelCities.numberOf("x-neom"), neom.id)
        assertTrue(neom.id < 0)
        assertEquals("Saudi Arabia", neom.countryEnglish)
        val all = catalog.withExtra(extra)
        assertEquals(neom, all.city(neom.id))
        assertEquals(listOf(neom), all.search("نيوم"))
        assertEquals(catalog, catalog.withExtra(emptyList()))
    }

    @Test fun quickCitiesNeedTwoThatExist() {
        val all = catalog.withExtra(PanelCities.extra(json("""[{"id": "x-neom", "name_ar": "نيوم", "name_en": "NEOM", "country": "SA",
            "lat": 28.0, "lon": 35.2, "zone": "Asia/Riyadh"}]"""), catalog::countryNames))
        val exists = { id: Int -> all.city(id) != null }
        assertEquals(listOf(104515, PanelCities.numberOf("x-neom"), 108410),
            PanelCities.quick(json("""[104515, "x-neom", 999, "x-gone", 108410, 104515, "104515"]"""), exists))
        assertNull(PanelCities.quick(json("[104515, 999]"), exists))
        assertNull(PanelCities.quick(json("{}"), exists))
        assertNull(PanelCities.quick(null, exists))
    }

    @Test fun coloursNeedEnoughContrast() {
        val c = PanelColors.parse(json("""{"light": {"accent": "#1A5C3A", "ink": "#111111", "page": "#FFFFFF", "gold": "red"},
            "dark": {"ink": "#222222", "page": "#111111"}}"""))
        assertEquals(mapOf("accent" to 0x1A5C3AL, "ink" to 0x111111L, "page" to 0xFFFFFFL), c.light)
        assertEquals(emptyMap(), c.dark, "ink on page under 4.5:1")
        // Only a page: checked against the app's own ink.
        assertEquals(emptyMap(), PanelColors.parse(json("""{"light": {"page": "#25372B"}}""")).light)
        assertEquals(mapOf("gold" to 0xC09040L), PanelColors.parse(json("""{"dark": {"gold": "#c09040"}}""")).dark)
        assertTrue(PanelColors.parse(json("[]")).isEmpty)
        assertEquals(21.0, PanelColors.contrast(0x000000, 0xFFFFFF), 0.01)
    }

    @Test fun theWidgetNeedsAStyleAndWords() {
        assertNull(PanelWidgets.parse(null))
        assertNull(PanelWidgets.parse(json("""{"style": "poster", "title": "x"}""")))
        assertNull(PanelWidgets.parse(json("""{"style": "big_text"}""")))
        assertNull(PanelWidgets.parse(json("""{"style": "number_title", "title": "أيام"}""")), "a number is needed")
        val w = assertNotNull(PanelWidgets.parse(json("""{"style": "number_title", "title": "باقي على رمضان", "body": "", "number": 12,
            "image": "../x.png", "opens": "prayer_times"}""")))
        assertEquals("12", w.number); assertNull(w.image); assertEquals("waqar://prayer/times", w.link)
        val photo = assertNotNull(PanelWidgets.parse(json("""{"style": "photo_text", "title": "عيدكم مبارك", "body": "من فريق وقار",
            "image": "widgets/eid.jpg", "opens": "javascript:alert(1)"}""")))
        assertEquals("widgets/eid.jpg", photo.image); assertEquals("none", photo.opens); assertEquals("waqar://home", photo.link)
        assertEquals("https://waqarapp.com/eid", PanelWidgets.parse(json("""{"style": "big_text", "body": "x", "opens": "https://waqarapp.com/eid"}"""))?.link)
        assertEquals("waqar://home", PanelWidgets.parse(json("""{"style": "big_text", "body": "x", "opens": "page:eid"}"""))?.link)
        // The widgets' snapshot keeps it.
        val snapshot = WidgetSnapshot(1, panelWidget = photo)
        assertEquals(photo, WidgetSnapshot.parse(snapshot.toJson())?.panelWidget)
        assertNull(WidgetSnapshot.parse(WidgetSnapshot(1).toJson())?.panelWidget)
    }
}
