// SPDX-License-Identifier: AGPL-3.0-or-later

/// What can listen for a language on this device (ADR-0024).
enum DictationAvailability {
  /// A recognizer that works on the device only: the voice never leaves it.
  onDevice,

  /// Only the device's recognition service (Apple's or Google's), which may send the voice to
  /// them.
  deviceService,

  /// Nothing can listen for this language (often F-Droid devices without a recognition service).
  none,
}

/// What a tap on the microphone does ([dictationRoute]).
enum DictationRoute {
  /// Listen with the on-device recognizer.
  onDevice,

  /// Listen with the device's recognition service: a parent switched it on.
  deviceService,

  /// Explain that only the device's service could listen and offer to allow it behind the parent
  /// gate; typing always works.
  explain,

  /// Explain that this device can't listen; typing works.
  none,
}

/// The rule of ADR-0024 (owner, 2026-12-19): speech is recognized on the device. The device's
/// recognition service, which may send the voice to Apple or Google, is used only when a parent
/// allowed it ([allowDeviceService]); even then the on-device recognizer is preferred when one
/// exists for the language.
DictationRoute dictationRoute(DictationAvailability availability,
        {required bool allowDeviceService}) =>
    switch (availability) {
      DictationAvailability.onDevice => DictationRoute.onDevice,
      DictationAvailability.deviceService => allowDeviceService
          ? DictationRoute.deviceService
          : DictationRoute.explain,
      DictationAvailability.none => DictationRoute.none,
    };

/// Text heard so far: partial while the child speaks, final once the recognizer is done.
final class DictationText {
  const DictationText(this.text, {required this.isFinal});

  final String text;
  final bool isFinal;

  @override
  bool operator ==(Object other) =>
      other is DictationText && other.text == text && other.isFinal == isFinal;

  @override
  int get hashCode => Object.hash(text, isFinal);

  @override
  String toString() => 'DictationText(${isFinal ? 'final' : 'partial'})';
}

/// Why listening stopped without text.
enum DictationProblem {
  /// The microphone or speech recognition is not allowed (the device's settings can change it).
  permissionDenied,

  /// No recognizer for the language may listen now (e.g. the on-device model isn't installed).
  unavailable,

  /// Nothing was heard.
  noSpeech,

  /// Anything else the recognizer reported.
  failed,
}

/// The error of a [Dictation.listen] stream.
final class DictationFailure implements Exception {
  const DictationFailure(this.problem);

  final DictationProblem problem;

  @override
  String toString() => 'DictationFailure(${problem.name})';
}

/// Speech to text on this device (part `dictation` of `audio`, ADR-0024). The recognized text is
/// text in the app: it becomes a prompt and leaves the device only like typed text.
abstract interface class Dictation {
  /// What can listen for [language] (BCP 47, e.g. `de-DE`); never asks for a permission.
  Future<DictationAvailability> availability(String language);

  /// Listens for [language] and streams what is heard, ending after the final text; errors are
  /// [DictationFailure]s. [onDeviceOnly] (the default) never starts a recognizer that may use the
  /// network; false (only on [DictationRoute.deviceService]) may use the device's service, an
  /// on-device recognizer still first. Asks for the microphone and speech permissions at the
  /// first call. Cancelling the subscription stops listening.
  Stream<DictationText> listen(String language, {bool onDeviceOnly = true});

  /// Stops listening; the stream then ends with the final text heard so far.
  Future<void> stop();
}

/// No dictation: platforms without a recognizer, and tests.
final class NoDictation implements Dictation {
  const NoDictation();

  @override
  Future<DictationAvailability> availability(String language) async =>
      DictationAvailability.none;

  @override
  Stream<DictationText> listen(String language, {bool onDeviceOnly = true}) =>
      Stream.error(const DictationFailure(DictationProblem.unavailable));

  @override
  Future<void> stop() async {}
}
