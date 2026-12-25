// SPDX-License-Identifier: AGPL-3.0-or-later

package app.kritzeltheater.kritzel_theater

import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var dictation: AudioDictationChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Own platform channels: one file per channel next to this activity (native code home
        // rule, architecture §8).
        dictation = AudioDictationChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        // The flavour's own channels: Play Integrity in `play` (src/play/), none in `fdroid`.
        FlavourChannels.register(this, flutterEngine)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == AudioDictationChannel.PERMISSION_REQUEST) {
            dictation?.onPermissionResult(
                grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            )
        }
    }

    override fun onDestroy() {
        dictation?.cancel()
        super.onDestroy()
    }
}
