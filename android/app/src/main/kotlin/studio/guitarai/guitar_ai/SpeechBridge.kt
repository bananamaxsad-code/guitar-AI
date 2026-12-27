package studio.guitarai.guitar_ai

import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Single utterance, using only the on-device recognizer. Never switch to a network engine. */
class SpeechBridge(private val context: Context, messenger: BinaryMessenger) {
    private val handler = Handler(Looper.getMainLooper())
    private var recognizer: SpeechRecognizer? = null
    private var result: MethodChannel.Result? = null
    private val timeout = Runnable { cancel() }

    private fun available(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            SpeechRecognizer.isOnDeviceRecognitionAvailable(context)

    init {
        MethodChannel(messenger, "guitar/speech").setMethodCallHandler { call, reply ->
            when (call.method) {
                "available" -> reply.success(available())
                "cancel" -> { cancel(); reply.success(null) }
                "listen" -> {
                    cancel()
                    result = reply
                    try { listen(call.arguments as String) }
                    catch (_: Exception) { cancel() }
                }
                else -> reply.notImplemented()
            }
        }
    }

    private fun listen(locale: String) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || !available()) return cancel()
        val engine = SpeechRecognizer.createOnDeviceSpeechRecognizer(context)
        recognizer = engine
        engine.setRecognitionListener(object : RecognitionListener {
            override fun onResults(values: Bundle) {
                if (recognizer !== engine) return
                val words = values.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                complete(words?.firstOrNull())
            }
            override fun onError(error: Int) { if (recognizer === engine) cancel() }
            override fun onReadyForSpeech(params: Bundle?) {}
            override fun onBeginningOfSpeech() {}
            override fun onRmsChanged(rmsdB: Float) {}
            override fun onBufferReceived(buffer: ByteArray?) {}
            override fun onEndOfSpeech() {}
            override fun onPartialResults(partialResults: Bundle?) {}
            override fun onEvent(eventType: Int, params: Bundle?) {}
        })
        handler.postDelayed(timeout, 11000L)
        engine.startListening(Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, locale)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
        })
    }

    fun cancel() = complete(null)

    private fun complete(text: String?) {
        handler.removeCallbacks(timeout)
        val engine = recognizer
        recognizer = null
        engine?.cancel()
        engine?.destroy()
        result?.success(text)
        result = null
    }
}
