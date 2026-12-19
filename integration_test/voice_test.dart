// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/features/audio/voices/data/flutter_tts_voice.dart';
import 'package:kritzel_theater/features/audio/voices/domain/spoken_line.dart';
import 'package:kritzel_theater/features/audio/voices/domain/voice_source.dart';

/// The text-to-speech voice source on a real device (iOS simulator, Android emulator).
///
/// CI simulators and emulators may have no engine or voice, so the test checks the adapter's
/// contract rather than audible output: a line either completes or throws [VoiceUnavailable]
/// (the runner then falls back to timed captions); any other exception or a hang fails. The
/// outcome goes into the job summary (`summary` in the report data, written by
/// `test_driver/integration_test.dart`).
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final summary = <String>[];
  void report(String line) {
    summary.add(line);
    binding.reportData = {...?binding.reportData, 'summary': summary};
  }

  /// Runs [line]; returns 'spoken' or the VoiceUnavailable reason. Other errors fail the test.
  Future<String> outcomeOf(Future<void> line, Duration limit) async {
    try {
      await line.timeout(limit);
      return 'spoken';
    } on VoiceUnavailable catch (e) {
      return 'VoiceUnavailable (${e.reason})';
    }
  }

  testWidgets('speaks a line or reports VoiceUnavailable', (tester) async {
    final voice = FlutterTtsVoice();
    final outcome = await outcomeOf(
      voice.speak(const SpokenLine(
          text: 'Hello from the theater.',
          language: 'en-US',
          speaker: NarratorSpeaker())),
      const Duration(seconds: 30),
    );
    report('voice line (en-US): $outcome');
  });

  testWidgets('stop ends a long line at once', (tester) async {
    final voice = FlutterTtsVoice();
    final line = voice.speak(const SpokenLine(
      text: 'Once upon a time a fox and a hedgehog walked through the woods, '
          'talking and laughing all the way to the old owl in the big oak tree.',
      language: 'en-US',
      speaker: NarratorSpeaker(),
    ));
    await Future<void>.delayed(const Duration(milliseconds: 500));
    await voice.stop();
    // A stopped line completes normally (or reports a missing engine) within a few seconds.
    final outcome = await outcomeOf(line, const Duration(seconds: 5));
    report('voice stop: ${outcome == 'spoken' ? 'line ended' : outcome}');
  });
}
