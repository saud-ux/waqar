package com.saudux.waqar.core

import java.time.ZoneId
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.doubleOrNull
import kotlinx.serialization.json.intOrNull

/**
 * D243 `quick_cities` and `extra_cities`. A city the owner adds gets a negative number made from its id, so it is
 * stored and chosen like the bundled ones (whose GeoNames numbers are all positive) and can stand in the quick list.
 */
object PanelCities {
    const val QUICK_KEY = "quick_cities"
    const val EXTRA_KEY = "extra_cities"
    const val MAX_EXTRA = 50
    const val MIN_QUICK = 2
    const val MAX_QUICK = 16

    private val extraId = Regex("x-[a-z0-9-]{1,40}")
    private val country = Regex("[A-Z]{2}")

    /** The same number on every phone and every launch for the same id. */
    fun numberOf(id: String): Int = -1 - (id.hashCode() and 0x3FFFFFFF)

    /**
     * The quick cities in order: GeoNames numbers, or an added city's "x-…" id. Null keeps the app's own list.
     * [exists] tells which are on the phone; fewer than [MIN_QUICK] of them is a mistake on the panel.
     */
    fun quick(value: JsonElement?, exists: (Int) -> Boolean): List<Int>? {
        val list = value as? JsonArray ?: return null
        val ids = list.mapNotNull { item ->
            val p = item as? JsonPrimitive ?: return@mapNotNull null
            if (p.isString) p.content.takeIf { extraId.matches(it) }?.let(::numberOf) else p.intOrNull?.takeIf { it > 0 }
        }.distinct().filter(exists).take(MAX_QUICK)
        return ids.takeIf { it.size >= MIN_QUICK }
    }

    /**
     * The added cities; a bad one is left out. [countryNames] gives the Arabic and English names of a country the
     * bundled list knows; another country shows its code.
     */
    fun extra(value: JsonElement?, countryNames: (String) -> Pair<String, String>?): List<City> {
        val list = value as? JsonArray ?: return emptyList()
        val numbers = HashSet<Int>()
        return list.asSequence().mapNotNull { item ->
            val f = item as? JsonObject ?: return@mapNotNull null
            val id = f.text("id")?.takeIf { extraId.matches(it) } ?: return@mapNotNull null
            val arabic = f.text("name_ar")?.trim()?.takeIf { it.isNotEmpty() && it.length <= 60 } ?: return@mapNotNull null
            val english = f.text("name_en")?.trim()?.takeIf { it.isNotEmpty() && it.length <= 60 } ?: return@mapNotNull null
            val code = f.text("country")?.takeIf { country.matches(it) } ?: return@mapNotNull null
            val lat = f.number("lat") ?: return@mapNotNull null
            val lon = f.number("lon") ?: return@mapNotNull null
            if (GeoPoint.of(lat, lon) == null) return@mapNotNull null
            val zone = f.text("zone")?.takeIf { it in ZoneId.getAvailableZoneIds() } ?: return@mapNotNull null
            val number = numberOf(id)
            if (!numbers.add(number)) return@mapNotNull null
            val names = countryNames(code) ?: (code to code)
            City(number, arabic, english, code, names.first, names.second, "", "", lat, lon, zone, 0)
        }.take(MAX_EXTRA).toList()
    }

    private fun JsonObject.text(name: String): String? = (this[name] as? JsonPrimitive)?.takeIf { it.isString }?.content
    private fun JsonObject.number(name: String): Double? = (this[name] as? JsonPrimitive)?.takeIf { !it.isString }?.doubleOrNull
}
