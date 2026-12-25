// SPDX-License-Identifier: AGPL-3.0-or-later

package app.kritzeltheater.kritzel_theater

import android.content.Context
import com.google.android.play.core.integrity.IntegrityManagerFactory
import com.google.android.play.core.integrity.IntegrityTokenRequest
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Google Play Integrity for Kritzel AI's registration (plan kritzel-ai-provider, ADR-0027), for
 * `ai_access`'s `kritzel_ai` part (`lib/features/ai_access/kritzel_ai/data/platform_attestation.dart`).
 * Play build only (src/play/, `playImplementation`); the F-Droid build has no such channel.
 *
 * Method on `kritzel/ai_access/play_integrity` (native code home rule, architecture §8: logs
 * nothing, opens no connection of its own; Google's service is reached by the Play Store app):
 * - `requestToken`: `{nonce, cloudProjectNumber?}` (the nonce is the key service's challenge),
 *   answers the integrity token. Errors answer the code `playIntegrity` with no content.
 */
class AiAccessPlayIntegrityChannel(context: Context, messenger: BinaryMessenger) {
    private val appContext = context.applicationContext

    init {
        MethodChannel(messenger, "kritzel/ai_access/play_integrity").setMethodCallHandler { call, result ->
            when (call.method) {
                "requestToken" -> {
                    val nonce = call.argument<String>("nonce")
                    if (nonce.isNullOrEmpty()) {
                        result.error("playIntegrity", "arguments", null)
                        return@setMethodCallHandler
                    }
                    val request = IntegrityTokenRequest.builder().setNonce(nonce)
                    call.argument<Number>("cloudProjectNumber")?.let {
                        request.setCloudProjectNumber(it.toLong())
                    }
                    try {
                        IntegrityManagerFactory.create(appContext)
                            .requestIntegrityToken(request.build())
                            .addOnSuccessListener { response -> result.success(response.token()) }
                            .addOnFailureListener { result.error("playIntegrity", "failed", null) }
                    } catch (error: RuntimeException) {
                        result.error("playIntegrity", "failed", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
