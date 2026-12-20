// SPDX-License-Identifier: AGPL-3.0-or-later

package app.kritzeltheater.kritzel_theater

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognitionSupport
import android.speech.RecognitionSupportCallback
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executor

/**
 * Speech to text for the part `dictation` of `audio`
 * (`lib/features/audio/dictation/data/dictation_channel.dart`; ADR-0024).
 *
 * Methods on `kritzel/audio/dictation` (native code home rule, architecture §8: logs no content,
 * opens no network connection itself):
 * - `availability {language}`: "onDevice" when Android's on-device recognizer (API 31+) can
 *   listen (API 33+: it has the language installed), "deviceService" when only the device's
 *   recognition service can, otherwise "none";
 * - `route {language, onDeviceOnly}`: the recognizer `start` would use (the native check that
 *   `onDeviceOnly` never leads to the device's service);
 * - `start {language, onDeviceOnly, session}`: asks for the microphone (the system's own prompt),
 *   then listens. With `onDeviceOnly` only `SpeechRecognizer.createOnDeviceSpeechRecognizer` is
 *   used: "prefer offline" (`EXTRA_PREFER_OFFLINE`) is no guarantee and doesn't count.
 *   `createSpeechRecognizer` (the device's service, may send the voice to Google or the
 *   phone's maker) only when the app passed `onDeviceOnly: false` (a parent allowed it).
 *   Errors: "permissionDenied", "unavailable", "failed";
 * - `stop`: stops listening; the final text follows.
 * Calls back on the same channel: `text {session, text, final}`, `error {session, code}`,
 * `done {session}`.
 */
class AudioDictationChannel(private val activity: Activity, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler {

    companion object {
        const val PERMISSION_REQUEST = 0x4b54
    }

    private enum class Route(val wire: String) {
        ON_DEVICE("onDevice"),
        DEVICE_SERVICE("deviceService"),
        NONE("none"),
    }

    private val channel = MethodChannel(messenger, "kritzel/audio/dictation")
    private val main = Handler(Looper.getMainLooper())
    private var recognizer: SpeechRecognizer? = null
    private var session = 0
    /** The session `start` was last called for; `stop` clears it, so a start still waiting for
     *  the permission prompt or the language check doesn't begin listening after it. */
    private var wanted: Int? = null
    private var finished = true
    private var pending: (() -> Unit)? = null
    private var pendingResult: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val language = call.argument<String>("language") ?: ""
        // Anything but an explicit false means on the device only.
        val onDeviceOnly = call.argument<Boolean>("onDeviceOnly") != false
        when (call.method) {
            "availability" -> onDeviceLanguage(language) { onDevice ->
                result.success(
                    when {
                        onDevice -> Route.ON_DEVICE.wire
                        SpeechRecognizer.isRecognitionAvailable(activity) ->
                            Route.DEVICE_SERVICE.wire
                        else -> Route.NONE.wire
                    }
                )
            }
            "route" -> onDeviceLanguage(language) { onDevice ->
                result.success(route(onDevice, onDeviceOnly).wire)
            }
            "start" -> start(language, onDeviceOnly, call.argument<Int>("session") ?: 0, result)
            "stop" -> {
                wanted = null
                recognizer?.stopListening()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    /** The one decision `start` follows: on the device when it can; the device's service only
     *  when the app passed `onDeviceOnly: false`. */
    private fun route(onDevice: Boolean, onDeviceOnly: Boolean): Route = when {
        onDevice -> Route.ON_DEVICE
        !onDeviceOnly && SpeechRecognizer.isRecognitionAvailable(activity) -> Route.DEVICE_SERVICE
        else -> Route.NONE
    }

    /** Whether the on-device recognizer can listen for [language]: API 31+; on API 33+ only
     *  when the language is installed on the device (checked, and on any doubt API 31's answer). */
    private fun onDeviceLanguage(language: String, answer: (Boolean) -> Unit) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            !SpeechRecognizer.isOnDeviceRecognitionAvailable(activity)
        ) {
            answer(false)
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            answer(true)
            return
        }
        val checker = try {
            SpeechRecognizer.createOnDeviceSpeechRecognizer(activity)
        } catch (e: Exception) {
            answer(true)
            return
        }
        var answered = false
        fun once(value: Boolean) {
            if (answered) return
            answered = true
            checker.destroy()
            answer(value)
        }
        val code = language.substringBefore('-').lowercase()
        fun has(languages: List<String>) =
            languages.any { it.replace('_', '-').substringBefore('-').lowercase() == code }
        try {
            checker.checkRecognitionSupport(
                intent(language),
                Executor { main.post(it) },
                object : RecognitionSupportCallback {
                    override fun onSupportResult(support: RecognitionSupport) =
                        once(has(support.installedOnDeviceLanguages))

                    override fun onError(error: Int) = once(true)
                },
            )
            main.postDelayed({ once(true) }, 2000)
        } catch (e: Exception) {
            once(true)
        }
    }

    private fun start(language: String, onDeviceOnly: Boolean, id: Int, result: MethodChannel.Result) {
        cancel()
        session = id
        wanted = id
        pendingResult?.success(null)
        pendingResult = null
        pending = null
        val begin = {
            onDeviceLanguage(language) { onDevice ->
                if (wanted == id) {
                    listen(language, route(onDevice, onDeviceOnly), id, result)
                } else {
                    // Stopped (or replaced) meanwhile.
                    result.success(null)
                    if (session == id) channel.invokeMethod("done", mapOf("session" to id))
                }
            }
        }
        if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            begin()
        } else {
            pending = begin
            pendingResult = result
            activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), PERMISSION_REQUEST)
        }
    }

    /** From [MainActivity.onRequestPermissionsResult]. */
    fun onPermissionResult(granted: Boolean) {
        val begin = pending ?: return
        val result = pendingResult
        pending = null
        pendingResult = null
        if (!granted) {
            result?.error("permissionDenied", null, null)
            return
        }
        // `begin` answers the start's result (it holds it).
        begin()
    }

    private fun listen(language: String, route: Route, id: Int, result: MethodChannel.Result) {
        val next = when (route) {
            // The guarantee of ADR-0024: only the on-device recognizer when on the device.
            Route.ON_DEVICE -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                SpeechRecognizer.createOnDeviceSpeechRecognizer(activity)
            } else null
            Route.DEVICE_SERVICE -> SpeechRecognizer.createSpeechRecognizer(activity)
            Route.NONE -> null
        }
        if (next == null) {
            result.error("unavailable", null, null)
            return
        }
        recognizer = next
        finished = false
        next.setRecognitionListener(Listener(id))
        try {
            next.startListening(intent(language))
            result.success(null)
        } catch (e: Exception) {
            cancel()
            result.error("failed", null, null)
        }
    }

    private fun intent(language: String) = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
        putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
        putExtra(RecognizerIntent.EXTRA_LANGUAGE, language)
        putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
        putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, activity.packageName)
    }

    /** Ends at once, without a final text. */
    fun cancel() {
        finished = true
        recognizer?.cancel()
        recognizer?.destroy()
        recognizer = null
    }

    private fun finish(id: Int) {
        if (id != session || finished) return
        finished = true
        recognizer?.destroy()
        recognizer = null
        channel.invokeMethod("done", mapOf("session" to id))
    }

    private fun text(bundle: Bundle?): String? =
        bundle?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull()

    private inner class Listener(private val id: Int) : RecognitionListener {
        override fun onPartialResults(partialResults: Bundle?) {
            if (id != session || finished) return
            val heard = text(partialResults) ?: return
            if (heard.isNotEmpty()) {
                channel.invokeMethod("text", mapOf("session" to id, "text" to heard, "final" to false))
            }
        }

        override fun onResults(results: Bundle?) {
            if (id != session || finished) return
            val heard = text(results) ?: ""
            channel.invokeMethod("text", mapOf("session" to id, "text" to heard, "final" to true))
            finish(id)
        }

        override fun onError(error: Int) {
            if (id != session || finished) return
            val code = when (error) {
                SpeechRecognizer.ERROR_NO_MATCH, SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "noSpeech"
                SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "permissionDenied"
                SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED,
                SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE -> "unavailable"
                else -> "failed"
            }
            channel.invokeMethod("error", mapOf("session" to id, "code" to code))
            finish(id)
        }

        override fun onReadyForSpeech(params: Bundle?) {}
        override fun onBeginningOfSpeech() {}
        override fun onRmsChanged(rmsdB: Float) {}
        override fun onBufferReceived(buffer: ByteArray?) {}
        override fun onEndOfSpeech() {}
        override fun onEvent(eventType: Int, params: Bundle?) {}
    }
}
