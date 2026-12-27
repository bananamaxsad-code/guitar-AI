package studio.guitarai.guitar_ai

import android.graphics.Bitmap
import android.graphics.Matrix
import android.util.Log
import com.google.mediapipe.framework.image.BitmapImageBuilder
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
                        worker.execute { closeModel() }
                        result.success(null)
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
        val width = args["width"] as Int
        val height = args["height"] as Int
        val y = args["y"] as ByteArray
        val u = args["u"] as ByteArray
        val v = args["v"] as ByteArray
        val row = args["row"] as Int
        val chroma = args["chroma"] as Int
        val step = args["stride"] as Int
        val pixels = IntArray(width * height)
        for (j in 0 until height) {
            for (i in 0 until width) {
                val k = (j / 2) * chroma + (i / 2) * step
                val l = ((y[j * row + i].toInt() and 255) - 16).coerceAtLeast(0) * 298
                val cb = (u[k].toInt() and 255) - 128
                val cr = (v[k].toInt() and 255) - 128
                val r = ((l + 409 * cr + 128) shr 8).coerceIn(0,255)
                val g = ((l - 100 * cb - 208 * cr + 128) shr 8).coerceIn(0,255)
                val b = ((l + 516 * cb + 128) shr 8).coerceIn(0,255)
                pixels[j * width + i] = (255 shl 24) or (r shl 16) or (g shl 8) or b
            }
        }
        val raw = Bitmap.createBitmap(pixels, width, height, Bitmap.Config.ARGB_8888)
        val matrix = Matrix().apply {
            postRotate((args["rotation"] as Int).toFloat())
            if (args["front"] == true) postScale(-1f, 1f)
        }
        val bmp = Bitmap.createBitmap(raw, 0, 0, width, height, matrix, false)
        val thumb = Bitmap.createScaledBitmap(bmp,64,64,true)
        val small = IntArray(4096)
        thumb.getPixels(small,0,64,0,0,64,64)
        val light = ByteArray(4096) { ((small[it] shr 8) and 255).toByte() }
        thumb.recycle()
        val mp = BitmapImageBuilder(bmp).build()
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
            try {
                mp.close()
            } finally {
                if (!bmp.isRecycled) bmp.recycle()
                if (raw !== bmp && !raw.isRecycled) raw.recycle()
            }
        }
    }

    private fun closeModel() {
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
