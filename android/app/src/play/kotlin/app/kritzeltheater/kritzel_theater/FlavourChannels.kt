// SPDX-License-Identifier: AGPL-3.0-or-later

package app.kritzeltheater.kritzel_theater

import android.content.Context
import io.flutter.embedding.engine.FlutterEngine

/**
 * The Play build's own channels (plan kritzel-ai-provider): Play Integrity for Kritzel AI. The
 * F-Droid build's FlavourChannels (src/fdroid/) registers none.
 */
object FlavourChannels {
    fun register(context: Context, engine: FlutterEngine) {
        AiAccessPlayIntegrityChannel(context, engine.dartExecutor.binaryMessenger)
    }
}
