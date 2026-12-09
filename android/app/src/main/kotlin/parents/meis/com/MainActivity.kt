package parents.meis.com

import android.graphics.Color
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.view.WindowManager
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        @Suppress("DEPRECATION")
        window.statusBarColor = Color.parseColor("#F4F8FC")
        WindowCompat.getInsetsController(window, window.decorView)
            .isAppearanceLightStatusBars = true
    }
    private val TAG = "SpecularGlassSensor"
    private val CHANNEL = "com.meis.parents/rotation_vector"
    private var sensorManager: SensorManager? = null
    private var rotationVectorSensor: Sensor? = null
    private var sensorEventListener: SensorEventListener? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        sensorManager = getSystemService(SENSOR_SERVICE) as SensorManager?
        rotationVectorSensor = sensorManager?.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)

        Log.d(TAG, "SensorManager initialized: ${sensorManager != null}")
        Log.d(TAG, "RotationVectorSensor available: ${rotationVectorSensor != null}")

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    Log.d(TAG, "EventChannel onListen called")

                    // Safely unregister any existing listener before registering a new one
                    sensorEventListener?.let {
                        sensorManager?.unregisterListener(it)
                    }
                    sensorEventListener = null

                    if (sensorManager == null || rotationVectorSensor == null || events == null) {
                        Log.w(TAG, "Rotation Vector sensor unavailable on this device")
                        events?.error("UNAVAILABLE", "Rotation Vector sensor not available on this device", null)
                        return
                    }

                    sensorEventListener = object : SensorEventListener {
                        private val rotationMatrix = FloatArray(9)
                        private val orientation = FloatArray(3)

                        override fun onSensorChanged(event: SensorEvent?) {
                            if (event == null || event.sensor.type != Sensor.TYPE_ROTATION_VECTOR) return
                            try {
                                val values = event.values
                                val rotationVector = if (values.size >= 4) {
                                    floatArrayOf(values[0], values[1], values[2], values[3])
                                } else {
                                    values
                                }
                                SensorManager.getRotationMatrixFromVector(rotationMatrix, rotationVector)
                                SensorManager.getOrientation(rotationMatrix, orientation)
                                // orientation[1] = pitch (radians), orientation[2] = roll (radians)
                                val pitch = orientation[1].toDouble()
                                val roll = orientation[2].toDouble()
                                events.success(doubleArrayOf(pitch, roll))
                            } catch (e: Exception) {
                                Log.e(TAG, "Error processing rotation vector event: ${e.message}")
                            }
                        }

                        override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
                    }

                    val registered = sensorManager?.registerListener(
                        sensorEventListener,
                        rotationVectorSensor,
                        SensorManager.SENSOR_DELAY_GAME
                    ) ?: false

                    Log.d(TAG, "registerListener result: $registered")

                    if (!registered) {
                        Log.w(TAG, "Failed to register rotation vector listener, sending EventChannel error")
                        events.error("REGISTRATION_FAILED", "Failed to register rotation vector listener", null)
                    }
                }

                override fun onCancel(arguments: Any?) {
                    Log.d(TAG, "EventChannel onCancel called")
                    sensorEventListener?.let {
                        sensorManager?.unregisterListener(it)
                    }
                    sensorEventListener = null
                }
            }
        )
    }
}
