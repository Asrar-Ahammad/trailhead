package com.trailhead.trailhead_mobile

import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel

class MainActivity : FlutterActivity() {
    private var stepsChannel: EventChannel? = null
    private var stepListener: SensorEventListener? = null
    private val sensors by lazy { getSystemService(SENSOR_SERVICE) as SensorManager }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        stepsChannel = EventChannel(flutterEngine.dartExecutor.binaryMessenger, "trailhead/steps")
        stepsChannel?.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                stopSteps()
                for (type in listOf(Sensor.TYPE_STEP_DETECTOR, Sensor.TYPE_STEP_COUNTER)) {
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
                        if (sensors.registerListener(listener, sensor, SensorManager.SENSOR_DELAY_NORMAL)) {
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
        stepsChannel?.setStreamHandler(null)
        stepsChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun stopSteps() {
        stepListener?.let { sensors.unregisterListener(it) }
        stepListener = null
    }
}
