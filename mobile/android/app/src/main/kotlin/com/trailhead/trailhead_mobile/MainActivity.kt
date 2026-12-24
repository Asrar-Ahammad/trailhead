package com.trailhead.trailhead_mobile

import android.Manifest
import android.content.ContentValues
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.media.MediaScannerConnection
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var stepsChannel: EventChannel? = null
    private var downloadsChannel: MethodChannel? = null
    private var stepListener: SensorEventListener? = null
    private val sensors by lazy { getSystemService(SENSOR_SERVICE) as SensorManager }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "trailhead/model_device")
            .setMethodCallHandler { call, result ->
                if (call.method != "resources") {
                    result.notImplemented()
                } else {
                    try {
                        val memory = android.app.ActivityManager.MemoryInfo()
                        getSystemService(android.app.ActivityManager::class.java).getMemoryInfo(memory)
                        val power = getSystemService(android.os.PowerManager::class.java)
                        val network = getSystemService(android.net.ConnectivityManager::class.java)
                        val caps = network.getNetworkCapabilities(network.activeNetwork)
                        result.success(mapOf(
                            "storage" to noBackupFilesDir.absolutePath,
                            "free" to noBackupFilesDir.usableSpace,
                            "total" to memory.totalMem, "available" to memory.availMem,
                            "low" to memory.lowMemory,
                            "arm64" to (android.os.Process.is64Bit() && Build.SUPPORTED_64_BIT_ABIS.contains("arm64-v8a")),
                            "wifi" to (caps?.hasTransport(android.net.NetworkCapabilities.TRANSPORT_WIFI) == true),
                            "hot" to (Build.VERSION.SDK_INT >= 29 && power.currentThermalStatus >= 3),
                            "saving" to power.isPowerSaveMode))
                    } catch (_: Exception) {
                        result.error("resources","Device information unavailable",null)
                    }
                }
            }
        downloadsChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "trailhead/downloads")
        downloadsChannel?.setMethodCallHandler { call, result ->
            if (call.method == "saveToDownloads") {
                val fileName = call.argument<String>("fileName")
                val content = call.argument<String>("content")
                val subDir = call.argument<String>("subDir") ?: "Trailhead_GPX"
                val mimeType = call.argument<String>("mimeType") ?: "application/gpx+xml"
                if (fileName.isNullOrBlank() || content == null) {
                    result.error("INVALID_ARGS", "fileName and content are required", null)
                    return@setMethodCallHandler
                }
                try {
                    val savedPath = saveTextToPublicDownloads(fileName, content, subDir, mimeType)
                    result.success(savedPath)
                } catch (e: Exception) {
                    result.error("DOWNLOAD_WRITE_FAILED", e.message, null)
                }
            } else {
                result.notImplemented()
            }
        }
        stepsChannel = EventChannel(flutterEngine.dartExecutor.binaryMessenger, "trailhead/steps")
        stepsChannel?.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                stopSteps()
                for (type in listOf(Sensor.TYPE_STEP_COUNTER, Sensor.TYPE_STEP_DETECTOR)) {
                    val sensor = sensors.getDefaultSensor(type) ?: continue
                    var lastCounter: Int? = null
                    val listener = object : SensorEventListener {
                        override fun onSensorChanged(event: SensorEvent) {
                            val delta = if (type == Sensor.TYPE_STEP_DETECTOR) {
                                1
                            } else {
                                val count = event.values[0].toInt()
                                val previous = lastCounter
                                lastCounter = count
                                if (previous == null) 0 else (count - previous).coerceAtLeast(0)
                            }
                            if (delta > 0) events.success(delta)
                        }

                        override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
                    }
                    try {
                        if (sensors.registerListener(listener, sensor, SensorManager.SENSOR_DELAY_UI, 0)) {
                            stepListener = listener
                            return
                        }
                    } catch (error: SecurityException) {
                        events.error("STEP_PERMISSION", error.message, null)
                        return
                    }
                }
                events.error("STEP_SENSOR_UNAVAILABLE", "No step sensor is available.", null)
            }

            override fun onCancel(arguments: Any?) = stopSteps()
        })
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        stopSteps()
        downloadsChannel?.setMethodCallHandler(null)
        downloadsChannel = null
        stepsChannel?.setStreamHandler(null)
        stepsChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun saveTextToPublicDownloads(
        fileName: String,
        content: String,
        subDir: String,
        mimeType: String,
    ): String {
        val bytes = content.toByteArray(Charsets.UTF_8)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val relativePath = "${Environment.DIRECTORY_DOWNLOADS}/$subDir"
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
                put(MediaStore.MediaColumns.RELATIVE_PATH, relativePath)
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
            val resolver = applicationContext.contentResolver
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("Failed to create MediaStore entry in Downloads")
            try {
                resolver.openOutputStream(uri)?.use { out ->
                    out.write(bytes)
                    out.flush()
                } ?: throw IllegalStateException("Failed to open output stream for $uri")
                values.clear()
                values.put(MediaStore.MediaColumns.IS_PENDING, 0)
                resolver.update(uri, values, null, null)
            } catch (e: Exception) {
                resolver.delete(uri, null, null)
                throw e
            }
            // Write a shareable copy in a unique cache directory so pending SHARE actions
            // are never overwritten by another export with the same fileName
            val shareDir = File(applicationContext.cacheDir, "share_${System.nanoTime()}").apply {
                mkdirs()
            }
            val cacheFile = File(shareDir, fileName)
            cacheFile.writeBytes(bytes)
            return cacheFile.absolutePath
        }

        val hasLegacyStoragePermission =
            Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
                ContextCompat.checkSelfPermission(
                    applicationContext,
                    Manifest.permission.WRITE_EXTERNAL_STORAGE,
                ) == PackageManager.PERMISSION_GRANTED

        if (hasLegacyStoragePermission) {
            try {
                @Suppress("DEPRECATION")
                val downloadsRoot = Environment.getExternalStoragePublicDirectory(
                    Environment.DIRECTORY_DOWNLOADS,
                )
                val targetDir = File(downloadsRoot, subDir).apply { mkdirs() }
                val outFile = File(targetDir, fileName)
                outFile.writeBytes(bytes)
                MediaScannerConnection.scanFile(
                    applicationContext,
                    arrayOf(outFile.absolutePath),
                    arrayOf(mimeType),
                    null,
                )
                return outFile.absolutePath
            } catch (_: SecurityException) {
                // Fall back to app-specific external Downloads directory below.
            }
        }

        val fallbackRoot =
            applicationContext.getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS)
                ?: applicationContext.cacheDir
        val fallbackDir = File(fallbackRoot, subDir).apply { mkdirs() }
        val fallbackFile = File(fallbackDir, fileName)
        fallbackFile.writeBytes(bytes)
        return fallbackFile.absolutePath
    }

    private fun stopSteps() {
        stepListener?.let { sensors.unregisterListener(it) }
        stepListener = null
    }
}
