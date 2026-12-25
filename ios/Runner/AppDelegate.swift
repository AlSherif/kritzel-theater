// SPDX-License-Identifier: AGPL-3.0-or-later

import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // Own platform channels: one file per channel next to the runner (native code home rule,
    // architecture §8).
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AudioPersonalVoice") {
      AudioPersonalVoiceChannel.register(with: registrar.messenger())
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AudioDictation") {
      AudioDictationChannel.register(with: registrar.messenger())
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AiAccessAppAttest") {
      AiAccessAppAttestChannel.register(with: registrar.messenger())
    }
  }
}
