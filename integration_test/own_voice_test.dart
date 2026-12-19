// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/features/audio/audio.dart' show DevicePlayback;
import 'package:kritzel_theater/features/audio/voices/data/bundled_voice_packs.dart';
import 'package:kritzel_theater/features/audio/voices/data/neural/onnx_voice.dart';
import 'package:kritzel_theater/features/audio/voices/data/neural/pcm.dart';
import 'package:kritzel_theater/features/audio/voices/data/neural_voice.dart';
import 'package:kritzel_theater/features/audio/voices/domain/spoken_line.dart';
import 'package:kritzel_theater/features/theater/stage/domain/role_voices.dart';

import 'support/voice_reference.dart';

/// The app's own voices on a real device (iOS simulator, Android emulator; ADR-0021), with the
/// voice packs the build carries (`scripts/fetch_assets.py`): per language the pack opens (on
/// Android copied once into app storage, on iOS used in place), ONNX Runtime loads the voice and
/// its G2P models, the evaluation's 30 kids' names all get phonemes (no word is ever dropped) and,
/// like its five lines, match the reference within the measured tolerance; a high and a deep
/// role keep the line's duration; one line plays through the real player to its end. Timings
/// (open, load, first line, real-time factor) go into the job summary.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final summary = <String>[];
  void report(String line) {
    summary.add(line);
    binding.reportData = {...?binding.reportData, 'summary': summary};
  }

  // Phoneme error rate tolerances: the measured mismatch on the emulator and the simulator
  // (2026-12-19: names 0.0 % German, 0.7 % English; lines 0.0 %), with room for one symbol more.
  const namesTolerance = 0.02;
  const linesTolerance = 0.01;

  for (final language in const ['de', 'en']) {
    testWidgets('own voice $language: names, lines, roles', (tester) async {
      final clock = Stopwatch()..start();
      final packs = BundledVoicePacks();
      final pack = (await packs.packs())
          .where((p) => p.language.startsWith(language))
          .firstOrNull;
      expect(pack, isNotNull,
          reason: 'the build carries the $language voice pack '
              '(python3 scripts/fetch_assets.py)');
      final files = await packs.files(pack!);
      expect(files, isNotNull);
      final opened = clock.elapsedMilliseconds;
      clock.reset();
      final voice = await OnnxVoice.load(language, files!);
      addTearDown(voice.close);
      report('$language (${pack.label}): open ${opened}ms, '
          'load ${clock.elapsedMilliseconds}ms');

      final reference = voiceReference[language]!;
      var errors = 0, total = 0;
      for (final (i, name) in referenceNames.indexed) {
        final got = (await voice.phonemize(name)).replaceAll('.', '');
        expect(got.trim(), isNotEmpty, reason: 'the name $name is spoken');
        final want = _symbols(reference['namePhonemes']![i]);
        errors += _distance(_symbols(got), want);
        total += want.length;
      }
      final names = errors / total;
      report('$language names: ${referenceNames.length} spoken, '
          'PER ${(100 * names).toStringAsFixed(1)} %');
      expect(names, lessThanOrEqualTo(namesTolerance));

      errors = 0;
      total = 0;
      var audio = 0.0, compute = 0;
      for (final (i, line) in reference['lines']!.indexed) {
        final timer = Stopwatch()..start();
        final phonemes = await voice.phonemize(line);
        final want = _symbols(reference['linePhonemes']![i]);
        errors += _distance(_symbols(phonemes), want);
        total += want.length;
        final pcm = await voice.synthesize(phonemes, lengthScale: 1.0);
        final seconds = pcm.length / voice.sampleRate;
        if (i == 0) {
          report('$language first line ${timer.elapsedMilliseconds}ms '
              'for ${seconds.toStringAsFixed(1)}s of audio');
        }
        audio += seconds;
        compute += timer.elapsedMilliseconds;
      }
      final lines = errors / total;
      report('$language lines: PER ${(100 * lines).toStringAsFixed(1)} %, '
          'real-time factor ${(compute / 1000 / audio).toStringAsFixed(3)}');
      expect(lines, lessThanOrEqualTo(linesTolerance));

      // Role voices: the highest and the deepest default keep the line's length. VITS draws its
      // durations with noise (noise_w), so two renders of one line differ by up to about 10 %
      // (measured 2026-12-19); the exact arithmetic is unit-tested in pcm_test.dart.
      final phonemes = await voice.phonemize(reference['lines']![1]);
      final plain = (await voice.synthesize(phonemes, lengthScale: 1.0)).length;
      for (final role in [defaultRoleVoices[3], defaultRoleVoices[4]]) {
        final pitch = neuralPitch(role.pitch);
        final pcm = resample(
            await voice.synthesize(phonemes,
                lengthScale: compensatedLengthScale(
                    base: 1.0, speed: 1.0, pitch: pitch)),
            pitch);
        expect((pcm.length - plain).abs() / plain, lessThan(0.2),
            reason: 'pitch $pitch keeps the duration');
      }
    }, timeout: const Timeout(Duration(minutes: 5)));
  }

  testWidgets('the own voice speaks a line to its end', (tester) async {
    final voice = NeuralVoice.device(
        packs: BundledVoicePacks(), playback: DevicePlayback());
    const line = SpokenLine(
      text: 'Hallo, ich bin Lotta, der kleine Drache.',
      language: 'de-DE',
      speaker: RoleLineSpeaker('lotta', VoiceShape(pitch: 1.2, speed: 1.0)),
    );
    final clock = Stopwatch()..start();
    await voice.prepare(const [line]);
    await voice.speak(line).timeout(const Duration(seconds: 60));
    report('own voice line spoken in ${clock.elapsedMilliseconds}ms '
        '(render and play)');
    // A second time comes from the clip cache.
    clock.reset();
    await voice.speak(line).timeout(const Duration(seconds: 30));
    report('again from the cache in ${clock.elapsedMilliseconds}ms');
  }, timeout: const Timeout(Duration(minutes: 3)));
}

List<String> _symbols(String s) =>
    s.replaceAll(' ', '').runes.map(String.fromCharCode).toList();

int _distance(List<String> a, List<String> b) {
  var previous = List<int>.generate(b.length + 1, (j) => j);
  for (var i = 1; i <= a.length; i++) {
    final current = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      current[j] = [
        previous[j] + 1,
        current[j - 1] + 1,
        previous[j - 1] + cost,
      ].reduce((x, y) => x < y ? x : y);
    }
    previous = current;
  }
  return previous[b.length];
}
