package com.zerocam.zerocam_app.location

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.location.GnssStatus
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import androidx.core.content.ContextCompat
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import com.google.android.gms.location.FusedLocationProviderClient
import com.google.android.gms.location.LocationCallback
import com.google.android.gms.location.LocationRequest
import com.google.android.gms.location.LocationResult
import com.google.android.gms.location.LocationServices
import com.google.android.gms.location.Priority
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * 零点相机的免费多源定位引擎：
 * 同时监听 GPS/北斗 Provider、网络 Provider、系统可用的融合 Provider。
 * 不接任何商业地图 API。所有位置都保留真实时间戳、精度和 Provider 信息。
 */
class MultiSourceLocationEngine(
  private val context: Context,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

  companion object {
    const val METHOD_CHANNEL = "com.zerocam/location"
    const val EVENT_CHANNEL = "com.zerocam/location_events"
  }

  private val mainHandler = Handler(Looper.getMainLooper())
  private val locationManager =
    context.getSystemService(Context.LOCATION_SERVICE) as LocationManager
  private val listeners = mutableMapOf<String, LocationListener>()
  private var methodChannel: MethodChannel? = null
  private var eventChannel: EventChannel? = null
  private var eventSink: EventChannel.EventSink? = null
  private var fusedCallback: LocationCallback? = null
  private var fusedClient: FusedLocationProviderClient? = null
  private var gnssCallback: GnssStatus.Callback? = null
  private var started = false
  private var satellitesTotal: Int? = null
  private var satellitesUsed: Int? = null

  fun register(messenger: BinaryMessenger) {
    methodChannel = MethodChannel(messenger, METHOD_CHANNEL).also {
      it.setMethodCallHandler(this)
    }
    eventChannel = EventChannel(messenger, EVENT_CHANNEL).also {
      it.setStreamHandler(this)
    }
  }

  fun dispose() {
    stop()
    methodChannel?.setMethodCallHandler(null)
    eventChannel?.setStreamHandler(null)
    methodChannel = null
    eventChannel = null
    eventSink = null
  }

  override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
    eventSink = events
  }

  override fun onCancel(arguments: Any?) {
    eventSink = null
    stop()
  }

  override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
    when (call.method) {
      "start" -> {
        start()
        result.success(capabilities())
      }
      "stop" -> {
        stop()
        result.success(null)
      }
      "capabilities" -> result.success(capabilities())
      else -> result.notImplemented()
    }
  }

  private fun hasPermission(permission: String): Boolean {
    return ContextCompat.checkSelfPermission(context, permission) ==
      PackageManager.PERMISSION_GRANTED
  }

  private fun capabilities(): Map<String, Any?> {
    val fine = hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)
    val coarse = hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
    val gpsEnabled = runCatching { locationManager.isProviderEnabled(LocationManager.GPS_PROVIDER) }
      .getOrDefault(false)
    val networkEnabled = runCatching { locationManager.isProviderEnabled(LocationManager.NETWORK_PROVIDER) }
      .getOrDefault(false)
    val serviceEnabled = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
      runCatching { locationManager.isLocationEnabled }.getOrDefault(gpsEnabled || networkEnabled)
    } else {
      gpsEnabled || networkEnabled
    }
    val gmsAvailable = gmsAvailability() == ConnectionResult.SUCCESS
    val frameworkFused = runCatching { locationManager.getProvider("fused") != null }
      .getOrDefault(false)
    return mapOf(
      "fineGranted" to fine,
      "coarseGranted" to coarse,
      "locationServiceEnabled" to serviceEnabled,
      "gpsProviderEnabled" to gpsEnabled,
      "networkProviderEnabled" to networkEnabled,
      "fusedAvailable" to (gmsAvailable || frameworkFused),
      "fusedSource" to when {
        gmsAvailable -> "gms"
        frameworkFused -> "framework"
        else -> "unavailable"
      },
    )
  }

  private fun gmsAvailability(): Int {
    return try {
      GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(context)
    } catch (_: Throwable) {
      ConnectionResult.SERVICE_MISSING
    }
  }

  @Suppress("MissingPermission")
  private fun start() {
    if (started) return
    val fine = hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)
    val coarse = hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
    if (!fine && !coarse) {
      emitStatus("system", "permission", "no location permission")
      return
    }
    started = true
    emitStatus("system", "started", null)

    // 先立即返回各 Provider 的最近缓存，Dart 层负责判断时效和精度。
    emitLastKnownCache(LocationManager.GPS_PROVIDER, "gps")
    emitLastKnownCache(LocationManager.NETWORK_PROVIDER, "network")

    startRawProvider(LocationManager.GPS_PROVIDER, "gps", fine)
    startRawProvider(LocationManager.NETWORK_PROVIDER, "network", fine || coarse)
    registerGnssStatus(fine)
    startFusedProvider(fine || coarse)
  }

  @Suppress("MissingPermission", "DEPRECATION")
  private fun startRawProvider(provider: String, label: String, permission: Boolean) {
    if (!permission) {
      emitStatus(label, "permission", "provider needs location permission")
      return
    }
    val available = runCatching { locationManager.getProvider(provider) != null }
      .getOrDefault(false)
    if (!available) {
      emitStatus(label, "unavailable", "provider not present")
      return
    }
    if (listeners.containsKey(provider)) return
    try {
      val listener = object : LocationListener {
        override fun onLocationChanged(location: Location) {
          emitLocation(label, location, cached = false)
        }

        @Deprecated("Deprecated in Java")
        override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {
          // Provider 状态变化在 onProviderEnabled/Disabled 里处理。
        }

        override fun onProviderEnabled(provider: String) {
          emitStatus(label, "enabled", null)
        }

        override fun onProviderDisabled(provider: String) {
          emitStatus(label, "disabled", null)
        }
      }
      locationManager.requestLocationUpdates(
        provider,
        1000L,
        0f,
        listener,
        Looper.getMainLooper(),
      )
      listeners[provider] = listener
      emitStatus(label, "started", null)
    } catch (e: SecurityException) {
      emitStatus(label, "permission", e.message)
    } catch (e: Throwable) {
      emitStatus(label, "error", e.message)
    }
  }

  @Suppress("MissingPermission", "DEPRECATION")
  private fun registerGnssStatus(fine: Boolean) {
    if (!fine) {
      emitStatus("gnss", "permission", "GNSS status needs precise location permission")
      return
    }
    if (gnssCallback != null) return
    try {
      val callback = object : GnssStatus.Callback() {
        override fun onSatelliteStatusChanged(status: GnssStatus) {
          try {
            var used = 0
            for (index in 0 until status.satelliteCount) {
              if (status.usedInFix(index)) used += 1
            }
            satellitesTotal = status.satelliteCount
            satellitesUsed = used
            emit(
              mapOf(
                "type" to "satellites",
                "total" to status.satelliteCount,
                "used" to used,
                "timestamp" to System.currentTimeMillis(),
              )
            )
          } catch (_: Throwable) {
            // 某些模拟器/设备不提供卫星信息。
          }
        }

        override fun onStopped() {
          emitStatus("gnss", "stopped", null)
        }

        override fun onStarted() {
          emitStatus("gnss", "started", null)
        }
      }
      locationManager.registerGnssStatusCallback(callback)
      gnssCallback = callback
      emitStatus("gnss", "started", null)
    } catch (e: SecurityException) {
      emitStatus("gnss", "permission", e.message)
    } catch (e: Throwable) {
      emitStatus("gnss", "error", e.message)
    }
  }

  @Suppress("MissingPermission")
  private fun startFusedProvider(permission: Boolean) {
    if (!permission) {
      emitStatus("fused", "permission", "fused provider needs location permission")
      return
    }
    val availability = gmsAvailability()
    if (availability == ConnectionResult.SUCCESS) {
      try {
        val client = LocationServices.getFusedLocationProviderClient(context)
        fusedClient = client
        val request = LocationRequest.Builder(
          Priority.PRIORITY_HIGH_ACCURACY,
          1000L,
        )
          .setMinUpdateIntervalMillis(500L)
          .setMaxUpdateDelayMillis(2000L)
          .setWaitForAccurateLocation(false)
          .build()
        val callback = object : LocationCallback() {
          override fun onLocationResult(result: LocationResult) {
            result.lastLocation?.let { emitLocation("fused", it, cached = false) }
          }
        }
        fusedCallback = callback
        client.requestLocationUpdates(request, callback, Looper.getMainLooper())
        client.lastLocation.addOnSuccessListener { location ->
          location?.let { emitLocation("fused", it, cached = true) }
        }
        emitStatus("fused", "started", "Google Play Services fused")
      } catch (e: SecurityException) {
        emitStatus("fused", "permission", e.message)
      } catch (e: Throwable) {
        emitStatus("fused", "error", e.message)
      }
      return
    }

    // 没有 GMS 时，如果系统 LocationManager 自身暴露了 fused Provider，也尝试使用。
    val frameworkFused = runCatching { locationManager.getProvider("fused") != null }
      .getOrDefault(false)
    if (frameworkFused) {
      startRawProvider("fused", "fused", permission)
    } else {
      emitStatus(
        "fused",
        "unavailable",
        "Google Play Services unavailable ($availability); no framework fused provider",
      )
    }
  }

  @Suppress("MissingPermission")
  private fun emitLastKnownCache(provider: String, label: String) {
    try {
      val location = locationManager.getLastKnownLocation(provider) ?: return
      emitLocation(label, location, cached = true)
    } catch (_: Throwable) {
      // 缓存不可用时不打断实时定位。
    }
  }

  private fun ageMs(location: Location): Long {
    val nowNanos = SystemClock.elapsedRealtimeNanos()
    val locationNanos = location.elapsedRealtimeNanos
    return ((nowNanos - locationNanos) / 1_000_000L).coerceAtLeast(0L)
  }

  private fun emitLocation(label: String, location: Location, cached: Boolean) {
    val map = mutableMapOf<String, Any?>(
      "type" to "fix",
      "provider" to label,
      "cached" to cached,
      "latitude" to location.latitude,
      "longitude" to location.longitude,
      "accuracy" to if (location.hasAccuracy()) location.accuracy.toDouble() else null,
      "altitude" to if (location.hasAltitude()) location.altitude else null,
      "speed" to if (location.hasSpeed()) location.speed.toDouble() else null,
      "bearing" to if (location.hasBearing()) location.bearing.toDouble() else null,
      "timestamp" to location.time,
      "ageMs" to ageMs(location),
      "satellites" to satellitesTotal,
      "satellitesUsed" to satellitesUsed,
    )
    emit(map)
  }

  private fun emitStatus(provider: String, status: String, message: String?) {
    emit(
      mapOf(
        "type" to "status",
        "provider" to provider,
        "status" to status,
        "message" to message,
        "timestamp" to System.currentTimeMillis(),
      )
    )
  }

  private fun emit(event: Map<String, Any?>) {
    val sink = eventSink ?: return
    if (Looper.myLooper() == Looper.getMainLooper()) {
      sink.success(event)
    } else {
      mainHandler.post { eventSink?.success(event) }
    }
  }

  @Suppress("DEPRECATION")
  private fun stop() {
    if (!started && listeners.isEmpty() && fusedCallback == null && gnssCallback == null) {
      return
    }
    started = false
    listeners.values.forEach { listener ->
      runCatching { locationManager.removeUpdates(listener) }
    }
    listeners.clear()
    fusedCallback?.let { callback ->
      runCatching { fusedClient?.removeLocationUpdates(callback) }
    }
    fusedCallback = null
    fusedClient = null
    gnssCallback?.let { callback ->
      runCatching { locationManager.unregisterGnssStatusCallback(callback) }
    }
    gnssCallback = null
    satellitesTotal = null
    satellitesUsed = null
  }
}
