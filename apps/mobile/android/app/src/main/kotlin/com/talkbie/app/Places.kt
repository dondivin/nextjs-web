package com.talkbie.app

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.location.Geocoder
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import java.util.concurrent.Executors

/// Where the phone is, once, when the person asks to send it (lib/services/place_service.dart). Never in the background.
object Places {
    private val work = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    fun listen(context: Context, e: FlutterEngine) {
        val app = context.applicationContext
        MethodChannel(e.dartExecutor.binaryMessenger, "talkbie/place").setMethodCallHandler { call, result ->
            when (call.method) {
                "allowed" -> result.success(allowed(app))
                "here" -> Look(app, result).start()
                "street" -> {
                    val lat = call.argument<Double>("lat") ?: 0.0
                    val lng = call.argument<Double>("lng") ?: 0.0
                    val locale = Locale.forLanguageTag(call.argument<String>("locale") ?: "en")
                    work.execute {
                        val name = street(app, lat, lng, locale)
                        main.post { result.success(name) }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun has(app: Context, p: String) = app.checkSelfPermission(p) == PackageManager.PERMISSION_GRANTED

    /// an approximate place is enough
    fun allowed(app: Context) = has(app, Manifest.permission.ACCESS_FINE_LOCATION) || has(app, Manifest.permission.ACCESS_COARSE_LOCATION)

    /// "KG 11 Ave 5, Remera, Kigali"; null: no network, or this phone has no such service
    @Suppress("DEPRECATION")
    private fun street(app: Context, lat: Double, lng: Double, locale: Locale): String? = try {
        val a = if (Geocoder.isPresent()) Geocoder(app, locale).getFromLocation(lat, lng, 1)?.firstOrNull() else null
        a?.let {
            val road = listOfNotNull(it.thoroughfare, it.subThoroughfare.takeIf { _ -> it.thoroughfare != null }).joinToString(" ")
            listOfNotNull(road, it.subLocality, it.locality ?: it.subAdminArea).filter { s -> s.isNotBlank() }.distinct().joinToString(", ").ifEmpty { null }
        }
    } catch (e: Exception) {
        null
    }

    /// One look: every source of the phone at once, the best answer wins.
    private class Look(private val app: Context, private val result: MethodChannel.Result) : LocationListener {
        private val lm = app.getSystemService(Context.LOCATION_SERVICE) as LocationManager
        private var best: Location? = null

        /// from now on the first answer is good enough
        private var late = false
        private var done = false

        fun start() {
            if (!allowed(app)) return result.error("denied", null, null)
            var asked = 0
            for (p in lm.getProviders(true)) {
                if (p == LocationManager.PASSIVE_PROVIDER) continue
                try {
                    lm.requestLocationUpdates(p, 0L, 0f, this, Looper.getMainLooper())
                    asked++
                } catch (e: SecurityException) {
                    // (the satellites, when only an approximate place is allowed)
                } catch (e: IllegalArgumentException) {
                    // (this source went away)
                }
            }
            if (asked == 0) return result.error("off", null, null)
            main.postDelayed({
                late = true
                if (best != null) finish()
            }, 8_000)
            main.postDelayed({ finish() }, 20_000)
        }

        override fun onLocationChanged(l: Location) {
            // (the phone may first repeat an old one)
            if (done || SystemClock.elapsedRealtimeNanos() - l.elapsedRealtimeNanos > 60_000_000_000L) return
            val b = best
            if (b == null || l.accuracy <= b.accuracy) best = l
            if (late || (l.hasAccuracy() && l.accuracy <= 30f)) finish()
        }

        private fun finish() {
            if (done) return
            done = true
            lm.removeUpdates(this)
            val l = best ?: return result.error("notFound", null, null)
            result.success(mapOf("lat" to l.latitude, "lng" to l.longitude, "acc" to if (l.hasAccuracy()) l.accuracy.toDouble() else null))
        }

        // (older Androids call these, and stop the app when they are missing)
        override fun onProviderEnabled(provider: String) {}
        override fun onProviderDisabled(provider: String) {}

        @Deprecated("Android 9 and older")
        override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
    }
}
