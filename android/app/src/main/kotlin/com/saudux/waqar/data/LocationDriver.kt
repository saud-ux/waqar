package com.saudux.waqar.data

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import android.location.Address
import android.location.Geocoder
import android.location.Location
import android.location.LocationManager
import android.os.Build
import android.os.CancellationSignal
import androidx.core.content.ContextCompat
import androidx.core.location.LocationManagerCompat
import com.saudux.waqar.core.Words
import java.util.Locale
import kotlin.coroutines.resume
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull

/**
 * City-level location, asked for only after the user's own tap. It is never written to a log. In the
 * background only with «السماح طوال الوقت», asked for from the travel card alone (D233).
 */
class LocationDriver(private val context: Context) {
    private val manager = context.getSystemService(LocationManager::class.java)

    val isAllowed: Boolean
        get() = ContextCompat.checkSelfPermission(context, PERMISSION) == PackageManager.PERMISSION_GRANTED

    /** Before Android 10 the location itself was allowed in the background. */
    val isAllowedInBackground: Boolean
        get() = isAllowed && (Build.VERSION.SDK_INT < 29 ||
            ContextCompat.checkSelfPermission(context, BackgroundLocation.PERMISSION) == PackageManager.PERMISSION_GRANTED)

    /**
     * D233: Android sends a fix to [TravelFixReceiver] after the phone has moved some kilometres, at most every
     * twenty minutes, from the network's coarse location: no GPS, and nothing while the phone stays in its city.
     * Asking again replaces the old request; it lasts until a restart, when the app asks again.
     */
    @SuppressLint("MissingPermission")
    fun followInBackground(on: Boolean) {
        val updates = TravelFixReceiver.pending(context)
        runCatching { manager.removeUpdates(updates) }
        if (!on || !isAllowedInBackground) return
        val provider = listOf(LocationManager.NETWORK_PROVIDER, LocationManager.PASSIVE_PROVIDER)
            .firstOrNull { runCatching { manager.isProviderEnabled(it) }.getOrDefault(false) } ?: return
        runCatching { manager.requestLocationUpdates(provider, BackgroundLocation.EVERY.toMillis(), BackgroundLocation.METRES, updates) }
    }

    /** One fix, or null when there is none within twenty seconds. */
    @SuppressLint("MissingPermission")
    suspend fun current(): Location? {
        if (!isAllowed) return null
        val fused = if (Build.VERSION.SDK_INT >= 31) listOf(LocationManager.FUSED_PROVIDER) else emptyList()
        val provider = (fused + LocationManager.NETWORK_PROVIDER + LocationManager.GPS_PROVIDER)
            .firstOrNull { runCatching { manager.isProviderEnabled(it) }.getOrDefault(false) } ?: return null
        return withTimeoutOrNull(20_000) {
            suspendCancellableCoroutine { continuation ->
                val signal = CancellationSignal()
                continuation.invokeOnCancellation { signal.cancel() }
                runCatching {
                    LocationManagerCompat.getCurrentLocation(manager, provider, signal, ContextCompat.getMainExecutor(context)) {
                        if (continuation.isActive) continuation.resume(it)
                    }
                }.onFailure { if (continuation.isActive) continuation.resume(null) }
            }
        }
    }

    data class Place(val countryCode: String?, val name: String?)

    /** The country and city name from the phone's own geocoder; null offline. It never gives a time zone. */
    suspend fun describe(latitude: Double, longitude: Double): Place? {
        if (!Geocoder.isPresent()) return null
        val geocoder = Geocoder(context, Locale.forLanguageTag(Words.language.code))
        val address: Address? = withTimeoutOrNull(8_000) {
            if (Build.VERSION.SDK_INT >= 33) {
                suspendCancellableCoroutine { continuation ->
                    geocoder.getFromLocation(latitude, longitude, 1, object : Geocoder.GeocodeListener {
                        override fun onGeocode(addresses: MutableList<Address>) { if (continuation.isActive) continuation.resume(addresses.firstOrNull()) }
                        override fun onError(message: String?) { if (continuation.isActive) continuation.resume(null) }
                    })
                }
            } else {
                @Suppress("DEPRECATION")
                withContext(Dispatchers.IO) { runCatching { geocoder.getFromLocation(latitude, longitude, 1)?.firstOrNull() }.getOrNull() }
            }
        }
        return address?.let { Place(it.countryCode, it.locality ?: it.subAdminArea) }
    }

    companion object {
        const val PERMISSION = Manifest.permission.ACCESS_COARSE_LOCATION
    }
}
