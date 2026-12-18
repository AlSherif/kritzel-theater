// SPDX-License-Identifier: AGPL-3.0-or-later

import AVFoundation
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
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "KritzelPersonalVoice") {
      PersonalVoiceChannel.register(with: registrar.messenger())
    }
  }
}

/// The parent's Apple Personal Voice (iOS 17+), for the theater's voice settings
/// (`lib/features/theater/data/personal_voice_channel.dart`).
///
/// Methods on `kritzel/personal_voice`:
/// - `status`: the app's authorization ("unsupported", "notDetermined", "denied", "authorized");
/// - `request`: asks iOS once (the system's own prompt) and answers the resulting status;
/// - `voices`: the device's Personal Voices once authorized (maps of `identifier`, `name`,
///   `locale`, `quality`, like flutter_tts's `getVoices`), otherwise an empty list.
///
/// The voice stays on the device: speaking goes through flutter_tts with the voice's identifier
/// (`AVSpeechSynthesisVoice(identifier:)`), which is local speech synthesis.
enum PersonalVoiceChannel {
  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "kritzel/personal_voice", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "status":
        result(status())
      case "request":
        request(result)
      case "voices":
        result(voices())
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private static func status() -> String {
    guard #available(iOS 17.0, *) else { return "unsupported" }
    return name(AVSpeechSynthesizer.personalVoiceAuthorizationStatus)
  }

  private static func request(_ result: @escaping FlutterResult) {
    guard #available(iOS 17.0, *) else {
      result("unsupported")
      return
    }
    AVSpeechSynthesizer.requestPersonalVoiceAuthorization { status in
      DispatchQueue.main.async { result(name(status)) }
    }
  }

  private static func voices() -> [[String: String]] {
    guard #available(iOS 17.0, *),
      AVSpeechSynthesizer.personalVoiceAuthorizationStatus == .authorized
    else { return [] }
    return AVSpeechSynthesisVoice.speechVoices()
      .filter { $0.voiceTraits.contains(.isPersonalVoice) }
      .map { voice in
        [
          "identifier": voice.identifier,
          "name": voice.name,
          "locale": voice.language,
          "quality": quality(voice.quality),
        ]
      }
  }

  @available(iOS 17.0, *)
  private static func name(_ status: AVSpeechSynthesizer.PersonalVoiceAuthorizationStatus)
    -> String
  {
    switch status {
    case .notDetermined: return "notDetermined"
    case .denied: return "denied"
    case .authorized: return "authorized"
    case .unsupported: return "unsupported"
    @unknown default: return "unsupported"
    }
  }

  @available(iOS 17.0, *)
  private static func quality(_ quality: AVSpeechSynthesisVoiceQuality) -> String {
    switch quality {
    case .premium: return "premium"
    case .enhanced: return "enhanced"
    default: return "default"
    }
  }
}
