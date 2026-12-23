package com.saudux.waqar.core

import java.text.Normalizer
import java.time.Instant
import java.time.ZoneId
import java.util.Locale
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.double
import kotlinx.serialization.json.int
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

data class City(
    val id: Int, val nameArabic: String, val nameEnglish: String, val countryCode: String,
    val countryArabic: String, val countryEnglish: String, val regionArabic: String, val regionEnglish: String,
    val latitude: Double, val longitude: Double, val zoneId: String, val population: Int,
) {
    val displayName get() = shown(nameArabic, nameEnglish)
    val countryDisplayName get() = shown(countryArabic, countryEnglish)
    val regionDisplayName get() = shown(regionArabic, regionEnglish)
    val point get() = GeoPoint(latitude, longitude)

    /** The list has Arabic and English names; a language written in Arabic letters reads the Arabic one. */
    private fun shown(arabic: String, english: String) = if (Words.language.isRtl) arabic.ifEmpty { english } else english.ifEmpty { arabic }
}

data class NearbyCity(val city: City, val distanceKm: Double)

/** Folding for SEARCH KEYS only; displayed names are never changed. */
object SearchNormalizer {
    fun key(text: String): String {
        val out = StringBuilder()
        for (ch in Normalizer.normalize(text, Normalizer.Form.NFD)) {
            when (Character.getType(ch).toByte()) {
                Character.NON_SPACING_MARK, Character.COMBINING_SPACING_MARK, Character.ENCLOSING_MARK -> continue
                else -> Unit
            }
            when (ch) {
                '\u0640', '\u061C', in '\u200B'..'\u200F', in '\u202A'..'\u202E', in '\u2066'..'\u2069', '\uFEFF' -> Unit
                '\u0622', '\u0623', '\u0625', '\u0671' -> out.append('ا')
                '\u0649', '\u0626' -> out.append('ي')
                '\u0629' -> out.append('ه')
                '\u0624' -> out.append('و')
                '-', '\'', '\u2018', '\u2019', '.', ',', '\u060C', '(', ')' -> out.append(' ')
                else -> out.append(ch)
            }
        }
        return out.toString().lowercase(Locale.ROOT).split(Regex("\\s+")).filter { it.isNotEmpty() }.joinToString(" ")
    }
}

/** The offline city list (GeoNames CC BY 4.0) with an in-memory search index. */
class CityCatalog(
    val cities: List<City>, val attribution: String = "", val rejectedCount: Int = 0, private val reviewed: Set<Int> = emptySet(),
) {
    private val byId = cities.asReversed().associateBy { it.id }
    private val searchKeys = cities.map { city ->
        val arabic = SearchNormalizer.key(city.nameArabic)
        buildList {
            add(arabic)
            add(SearchNormalizer.key(city.nameEnglish))
            if (arabic.startsWith("ال") && arabic.length > 3) add(arabic.drop(2))
        }.filter { it.isNotEmpty() }
    }
    private val regionKeys = cities.map { city ->
        listOf(
            SearchNormalizer.key(city.regionArabic).removePrefix("منطقه "),
            SearchNormalizer.key(city.regionEnglish).removeSuffix(" region").removeSuffix(" province"),
        ).filter { it.isNotEmpty() }
    }

    fun city(id: Int): City? = byId[id]

    /** D243: this list with the panel's added cities after it; the same attribution and review marks. */
    fun withExtra(extra: List<City>): CityCatalog =
        if (extra.isEmpty()) this else CityCatalog(cities + extra.filter { byId[it.id] == null }, attribution, rejectedCount, reviewed)

    /** D243: a country's Arabic and English names, as the bundled list has them. */
    fun countryNames(code: String): Pair<String, String>? =
        cities.firstOrNull { it.countryCode == code && it.countryEnglish.isNotEmpty() }?.let { it.countryArabic to it.countryEnglish }

    fun nearest(to: GeoPoint): NearbyCity? =
        cities.map { NearbyCity(it, to.distanceMeters(it.point) / 1000) }.minByOrNull { it.distanceKm }

    fun nearby(to: GeoPoint, withinKm: Double): List<NearbyCity> =
        cities.map { NearbyCity(it, to.distanceMeters(it.point) / 1000) }.filter { it.distanceKm <= withinKm }.sortedBy { it.distanceKm }

    fun search(query: String, limit: Int = 50): List<City> {
        val q = SearchNormalizer.key(query)
        if (q.isEmpty() || limit <= 0) return emptyList()
        val scored = cities.indices.mapNotNull { i ->
            val byName = searchKeys[i].minOfOrNull { key ->
                when {
                    key == q -> if (cities[i].population > 0) 0 else 1
                    key.startsWith(q) -> 2
                    key.contains(" $q") -> 3
                    key.contains(q) -> 4
                    else -> Int.MAX_VALUE
                }
            } ?: Int.MAX_VALUE
            val rank = if (q.length >= 3 && q in regionKeys[i]) minOf(byName, 1) else byName
            if (rank == Int.MAX_VALUE) null else rank to cities[i]
        }
        return scored.sortedWith(
            compareBy<Pair<Int, City>> { it.first }.thenByDescending { it.second.population }
                .thenByDescending { it.second.id in reviewed }.thenByDescending { it.second.nameArabic.isNotEmpty() }
                .thenBy { it.second.id },
        ).take(limit).map { it.second }
    }

    companion object {
        /** Throws IllegalArgumentException when the file is unreadable or has no valid city. */
        fun parse(json: String): CityCatalog {
            val root = Json.parseToJsonElement(json).jsonObject
            fun names(key: String): Map<String, List<String>> =
                requireNotNull(root[key] as? JsonObject) { "missing $key" }.mapValues { (_, v) -> v.jsonArray.map { it.jsonPrimitive.content } }
            val zones = requireNotNull(root["zones"] as? JsonArray) { "missing zones" }.map { it.jsonPrimitive.content }
            val validZones = zones.map { zoneOrNull(it) != null }
            val countries = names("countries")
            val regions = names("regions")
            val rows = requireNotNull(root["cities"] as? JsonArray) { "missing cities" }
            val reviewed = mutableSetOf<Int>()
            val cities = rows.mapNotNull { element ->
                val r = element.jsonArray
                fun text(i: Int) = r[i].jsonPrimitive.content
                val zone = r[7].jsonPrimitive.int
                val lat = r[5].jsonPrimitive.double
                val lon = r[6].jsonPrimitive.double
                if (validZones.getOrNull(zone) != true || GeoPoint.of(lat, lon) == null || text(2).isEmpty()) return@mapNotNull null
                val country = countries[text(3)] ?: listOf("", text(3))
                val region = regions[text(4)] ?: listOf("", "")
                val id = r[0].jsonPrimitive.int
                if (r.size > 9 && text(9) == "o") reviewed += id
                City(id, text(1), text(2), text(3), country.first(), country.last(), region.first(), region.last(),
                    lat, lon, zones[zone], r[8].jsonPrimitive.int)
            }
            require(cities.isNotEmpty()) { "no cities" }
            return CityCatalog(cities, root["attribution"]?.jsonPrimitive?.content.orEmpty(), rows.size - cities.size, reviewed)
        }
    }
}

@Serializable
enum class PlaceSource { MANUAL_CITY, GEOCODER, NEAREST_CITY }

@Serializable
data class ResolvedPlace(
    val latitude: Double, val longitude: Double, val zoneId: String, val countryCode: String?,
    /** null when not reliable, so no name is guessed. */
    val cityName: String?, val source: PlaceSource, val resolvedAtMillis: Long,
) {
    val point: GeoPoint? get() = GeoPoint.of(latitude, longitude)
    val zone: ZoneId? get() = zoneOrNull(zoneId)

    /** A GPS place is stored at about 1 km precision only (privacy; no history). */
    fun roundedForStorage(): ResolvedPlace =
        if (source == PlaceSource.MANUAL_CITY) this
        else copy(latitude = Math.round(latitude * 100) / 100.0, longitude = Math.round(longitude * 100) / 100.0)

    companion object {
        fun manual(city: City, at: Instant) = ResolvedPlace(city.latitude, city.longitude, city.zoneId, city.countryCode,
            city.displayName, PlaceSource.MANUAL_CITY, at.toEpochMilli())
    }
}

sealed interface PlaceResolution {
    enum class Reason { TIME_ZONE_UNKNOWN, TIME_ZONE_AMBIGUOUS, INVALID_COORDINATES }
    data class Resolved(val place: ResolvedPlace) : PlaceResolution
    data class Unavailable(val reason: Reason) : PlaceResolution
}

/**
 * Time zone for GPS coordinates WITHOUT ever substituting the device's zone.
 * Android's geocoder gives a country and a name but no time zone, so on Android the zone always
 * comes from [geocodedZone] when a caller has one, else from the nearest bundled cities.
 */
object TimeZoneResolver {
    const val NEAREST_CITY_MAX_KM = 75.0
    const val NEAREST_CITY_NAME_MAX_KM = 15.0
    const val BORDER_MARGIN_KM = 100.0
    const val SEARCH_RADIUS_KM = NEAREST_CITY_MAX_KM + BORDER_MARGIN_KM

    fun resolve(latitude: Double, longitude: Double, geocodedZone: String?, geocodedCountry: String?, geocodedName: String?,
                nearbyCities: List<NearbyCity>, deviceZone: ZoneId?, now: Instant): PlaceResolution {
        if (GeoPoint.of(latitude, longitude) == null) return PlaceResolution.Unavailable(PlaceResolution.Reason.INVALID_COORDINATES)
        fun place(zone: String, country: String?, name: String?, source: PlaceSource) =
            PlaceResolution.Resolved(ResolvedPlace(latitude, longitude, zone, country, name, source, now.toEpochMilli()))
        if (geocodedZone != null && zoneOrNull(geocodedZone) != null) {
            return place(geocodedZone, geocodedCountry?.uppercase(Locale.ROOT), geocodedName?.trim()?.ifEmpty { null }, PlaceSource.GEOCODER)
        }
        val sorted = nearbyCities.filter { it.distanceKm.isFinite() && it.distanceKm >= 0 }.sortedBy { it.distanceKm }
        val nearest = sorted.firstOrNull()?.takeIf { it.distanceKm <= NEAREST_CITY_MAX_KM }
        val zone = nearest?.let { zoneOrNull(it.city.zoneId) }
            ?: return PlaceResolution.Unavailable(PlaceResolution.Reason.TIME_ZONE_UNKNOWN)
        val neighbours = sorted.filter { it.distanceKm <= nearest.distanceKm + BORDER_MARGIN_KM }
        val sameEverywhere = neighbours.all { n -> zoneOrNull(n.city.zoneId)?.let { sameClock(zone, it, now) } == true }
        if (!sameEverywhere || (deviceZone != null && !sameClock(zone, deviceZone, now))) {
            return PlaceResolution.Unavailable(PlaceResolution.Reason.TIME_ZONE_AMBIGUOUS)
        }
        val inTown = nearest.distanceKm <= NEAREST_CITY_NAME_MAX_KM
        val oneCountry = neighbours.map { it.city.countryCode }.toSet().size == 1
        return place(nearest.city.zoneId, nearest.city.countryCode.takeIf { oneCountry || inTown },
            nearest.city.displayName.takeIf { inTown }, PlaceSource.NEAREST_CITY)
    }

    fun sameClock(a: ZoneId, b: ZoneId, at: Instant): Boolean =
        a.id == b.id || (a.rules.getOffset(at) == b.rules.getOffset(at) &&
            a.rules.nextTransition(at)?.instant == b.rules.nextTransition(at)?.instant)
}
