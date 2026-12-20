// SPDX-License-Identifier: AGPL-3.0-or-later

import AVFoundation
import Flutter
import Speech

/// Speech to text for the part `dictation` of `audio`
/// (`lib/features/audio/dictation/data/dictation_channel.dart`; ADR-0024).
///
/// Methods on `kritzel/audio/dictation` (native code home rule, architecture §8: logs no content,
/// opens no network connection itself):
/// - `availability {language}`: "onDevice" when `SFSpeechRecognizer` recognizes the language on
///   the device, "deviceService" when only Apple's service can, otherwise "none";
/// - `route {language, onDeviceOnly}`: the recognizer `start` would use (the native check that
///   `onDeviceOnly` never leads to Apple's service);
/// - `start {language, onDeviceOnly, session}`: asks for speech recognition and the microphone
///   (the system's own prompts, first time only), then listens; with `onDeviceOnly` the request
///   sets `requiresOnDeviceRecognition`, so the voice never leaves the device. Errors:
///   "permissionDenied", "unavailable", "failed";
/// - `stop`: ends the audio; the final text follows.
/// Calls back on the same channel: `text {session, text, final}`, `error {session, code}`,
/// `done {session}`.
enum AudioDictationChannel {
  private static var channel: FlutterMethodChannel?
  private static var listening: Listening?
  /// The session `start` was last called for; `stop` clears it, so a start still waiting for the
  /// permission prompts doesn't begin listening after it.
  private static var wanted: Int?

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "kritzel/audio/dictation", binaryMessenger: messenger)
    self.channel = channel
    channel.setMethodCallHandler { call, result in
      let arguments = call.arguments as? [String: Any] ?? [:]
      let language = arguments["language"] as? String ?? ""
      // Anything but an explicit false means on the device only.
      let onDeviceOnly = (arguments["onDeviceOnly"] as? Bool) ?? true
      switch call.method {
      case "availability":
        result(availability(language))
      case "route":
        result(route(language, onDeviceOnly: onDeviceOnly).name)
      case "start":
        start(
          language: language, onDeviceOnly: onDeviceOnly,
          session: arguments["session"] as? Int ?? 0, result: result)
      case "stop":
        wanted = nil
        listening?.stop()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private enum Route {
    case onDevice, deviceService, none
    var name: String {
      switch self {
      case .onDevice: return "onDevice"
      case .deviceService: return "deviceService"
      case .none: return "none"
      }
    }
  }

  private static func availability(_ language: String) -> String {
    guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: language)) else {
      return "none"
    }
    if recognizer.supportsOnDeviceRecognition { return "onDevice" }
    return recognizer.isAvailable ? "deviceService" : "none"
  }

  /// The one decision `start` follows: on the device when it can; Apple's service only when the
  /// app passed `onDeviceOnly: false` (a parent allowed it).
  private static func route(_ language: String, onDeviceOnly: Bool) -> Route {
    guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: language)) else {
      return .none
    }
    if recognizer.supportsOnDeviceRecognition { return .onDevice }
    return !onDeviceOnly && recognizer.isAvailable ? .deviceService : .none
  }

  private static func start(
    language: String, onDeviceOnly: Bool, session: Int, result: @escaping FlutterResult
  ) {
    listening?.cancel()
    listening = nil
    wanted = session
    let route = route(language, onDeviceOnly: onDeviceOnly)
    guard route != .none,
      let recognizer = SFSpeechRecognizer(locale: Locale(identifier: language))
    else {
      result(FlutterError(code: "unavailable", message: nil, details: nil))
      return
    }
    askPermissions { allowed in
      guard allowed else {
        result(FlutterError(code: "permissionDenied", message: nil, details: nil))
        return
      }
      guard wanted == session else {
        // Stopped (or replaced) while the prompts were open.
        result(nil)
        channel?.invokeMethod("done", arguments: ["session": session])
        return
      }
      let next = Listening(recognizer: recognizer, session: session) { method, arguments in
        channel?.invokeMethod(method, arguments: arguments)
      }
      do {
        try next.start(onDevice: route == .onDevice)
        listening = next
        result(nil)
      } catch {
        next.cancel()
        result(FlutterError(code: "failed", message: nil, details: nil))
      }
    }
  }

  /// Speech recognition, then the microphone; answers on the main queue.
  private static func askPermissions(_ done: @escaping (Bool) -> Void) {
    SFSpeechRecognizer.requestAuthorization { status in
      guard status == .authorized else {
        DispatchQueue.main.async { done(false) }
        return
      }
      let microphone: (Bool) -> Void = { granted in DispatchQueue.main.async { done(granted) } }
      if #available(iOS 17.0, *) {
        AVAudioApplication.requestRecordPermission(completionHandler: microphone)
      } else {
        AVAudioSession.sharedInstance().requestRecordPermission(microphone)
      }
    }
  }
}

/// One listening session: the microphone's buffers go into one recognition request.
private final class Listening {
  init(
    recognizer: SFSpeechRecognizer, session: Int,
    send: @escaping (String, [String: Any]) -> Void
  ) {
    self.recognizer = recognizer
    self.session = session
    self.send = send
  }

  private let recognizer: SFSpeechRecognizer
  private let session: Int
  private let send: (String, [String: Any]) -> Void
  private let engine = AVAudioEngine()
  private let request = SFSpeechAudioBufferRecognitionRequest()
  private var task: SFSpeechRecognitionTask?
  private var finished = false
  private var previousAudio: (AVAudioSession.Category, AVAudioSession.Mode, AVAudioSession.CategoryOptions)?

  func start(onDevice: Bool) throws {
    // The guarantee of ADR-0024: on the device means the request may not use Apple's service.
    request.requiresOnDeviceRecognition = onDevice
    request.shouldReportPartialResults = true
    request.addsPunctuation = true

    let audio = AVAudioSession.sharedInstance()
    previousAudio = (audio.category, audio.mode, audio.categoryOptions)
    try audio.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker])
    try audio.setActive(true, options: .notifyOthersOnDeactivation)

    let input = engine.inputNode
    let format = input.outputFormat(forBus: 0)
    // No microphone (e.g. none connected): installTap would raise an exception, not an error.
    guard format.sampleRate > 0, format.channelCount > 0 else {
      throw NSError(domain: "AudioDictationChannel", code: 1)
    }
    input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
      self?.request.append(buffer)
    }
    engine.prepare()
    try engine.start()

    task = recognizer.recognitionTask(with: request) { [weak self] result, error in
      DispatchQueue.main.async { self?.handle(result: result, error: error) }
    }
  }

  private func handle(result: SFSpeechRecognitionResult?, error: Error?) {
    guard !finished else { return }
    if let result = result {
      send(
        "text",
        [
          "session": session, "text": result.bestTranscription.formattedString,
          "final": result.isFinal,
        ])
      if result.isFinal {
        finish()
        return
      }
    }
    if let error = error as NSError? {
      // 1110: no speech detected.
      let code = error.domain == "kAFAssistantErrorDomain" && error.code == 1110
        ? "noSpeech" : "failed"
      send("error", ["session": session, "code": code])
      finish()
    }
  }

  /// Ends the audio; the recognizer then delivers the final text.
  func stop() {
    guard engine.isRunning else { return }
    engine.stop()
    engine.inputNode.removeTap(onBus: 0)
    request.endAudio()
  }

  /// Ends at once, without a final text.
  func cancel() {
    finished = true
    task?.cancel()
    stopAudio()
  }

  private func finish() {
    finished = true
    stopAudio()
    send("done", ["session": session])
  }

  private func stopAudio() {
    if engine.isRunning {
      engine.stop()
      engine.inputNode.removeTap(onBus: 0)
      request.endAudio()
    }
    let audio = AVAudioSession.sharedInstance()
    try? audio.setActive(false, options: .notifyOthersOnDeactivation)
    if let (category, mode, options) = previousAudio {
      try? audio.setCategory(category, mode: mode, options: options)
      previousAudio = nil
    }
  }
}
