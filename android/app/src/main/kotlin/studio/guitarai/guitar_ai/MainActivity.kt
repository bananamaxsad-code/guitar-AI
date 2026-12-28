package studio.guitarai.guitar_ai

import android.util.Log
import com.google.mediapipe.tasks.core.BaseOptions
import com.google.mediapipe.tasks.vision.core.RunningMode
import com.google.mediapipe.tasks.vision.handlandmarker.HandLandmarker
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private var speech: SpeechBridge? = null
    private val worker = Executors.newSingleThreadExecutor()
    private val converter = HandFrameConverter()
    private var model: HandLandmarker? = null
    private var lastTimestamp = -1L
    private var announced = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        speech = SpeechBridge(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "guitar/hands")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "release" -> {
                        worker.execute {
                            try {
                                closeModel()
                                runOnUiThread { result.success(null) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("vision", e.javaClass.simpleName, null) }
                            }
                        }
                    }
                    "detect" -> worker.execute {
                        try {
                            val output = frame(call.arguments as Map<*, *>)
                            runOnUiThread { result.success(output) }
                        } catch (e: Throwable) {
                            Log.w("GuitarVision", "Landmark inference unavailable", e)
                            runOnUiThread { result.error("vision", e.javaClass.simpleName, null) }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun openModel(): HandLandmarker {
        val options = HandLandmarker.HandLandmarkerOptions.builder()
            .setBaseOptions(BaseOptions.builder()
                .setModelAssetPath("flutter_assets/assets/models/hand_landmarker.task").build())
            .setRunningMode(RunningMode.VIDEO)
            .setNumHands(2)
            .setMinHandDetectionConfidence(0.60f)
            .setMinHandPresenceConfidence(0.60f)
            .setMinTrackingConfidence(0.55f)
            .build()
        return HandLandmarker.createFromOptions(applicationContext, options)
    }

    private fun frame(args: Map<*, *>): Map<String, Any> {
        val (mp, light) = converter.convert(args)
        try {
            val detector = model ?: openModel().also { model = it }
            lastTimestamp = maxOf(lastTimestamp + 1, (args["ms"] as Number).toLong())
            val found = detector.detectForVideo(mp, lastTimestamp)
            if (!announced) {
                Log.i("GuitarVision", "HandLandmarker VIDEO inference completed")
                announced = true
            }
            val hands = found.landmarks().mapIndexed { i, hand ->
                val label = found.handedness()[i].firstOrNull()
                mapOf("side" to (label?.categoryName() ?: ""),
                    "score" to (label?.score()?.toDouble() ?: 0.0),
                    "points" to hand.flatMap { listOf(it.x().toDouble(),it.y().toDouble()) })
            }
            return mapOf("hands" to hands, "grid" to light)
        } finally {
            mp.close()
        }
    }

    private fun closeModel() {
        converter.clear()
        model?.close()
        model = null
        lastTimestamp = -1L
    }
    override fun onPause() {
        speech?.cancel()
        super.onPause()
    }
    override fun onDestroy() {
        worker.execute { closeModel() }
        worker.shutdown()
        super.onDestroy()
    }
}
