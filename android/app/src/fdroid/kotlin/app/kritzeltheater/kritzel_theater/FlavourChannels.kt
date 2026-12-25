// SPDX-License-Identifier: AGPL-3.0-or-later

package app.kritzeltheater.kritzel_theater

import android.content.Context
import io.flutter.embedding.engine.FlutterEngine

/**
 * The F-Droid build has no flavour-only channels (no Play Integrity, no Kritzel AI: plan
 * kritzel-ai-provider); the Play build's FlavourChannels lives in src/play/.
 */
object FlavourChannels {
    @Suppress("UNUSED_PARAMETER")
    fun register(context: Context, engine: FlutterEngine) {}
}
