// SPDX-License-Identifier: AGPL-3.0-or-later

package app.kritzeltheater.kritzel_theater

import android.content.Context
import io.flutter.embedding.engine.FlutterEngine

/**
 * The developer lab (the story player, tool/story_player_main.dart) has no flavour-only channels:
 * like the F-Droid build it carries no Play Integrity; the Play build's FlavourChannels lives in src/play/.
 */
object FlavourChannels {
    @Suppress("UNUSED_PARAMETER")
    fun register(context: Context, engine: FlutterEngine) {}
}
