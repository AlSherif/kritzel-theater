// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/voices/data/clip_cache.dart';
import 'package:kritzel_theater/features/audio/voices/data/neural/neural_engine.dart';
import 'package:kritzel_theater/features/audio/voices/data/neural/pcm.dart';
import 'package:kritzel_theater/features/audio/voices/data/neural_voice.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/audio/voices/domain/voice_choice.dart';
import 'package:kritzel_theater/features/audio/voices/domain/voice_packs.dart';

import 'voice_fakes.dart';

/// Packs whose files "open" (the engine is a fake).
class OpenPacks extends FakeVoicePacks {
  OpenPacks(super.present);

  @override
  Future<VoicePackFiles?> files(VoicePack pack) async =>
      const VoicePackFiles(model: 'm', config: 'c', phonemizer: {});
}

/// An engine that renders one sample per phoneme character, 100 samples per second.
class FakeEngine implements NeuralEngine {
  FakeEngine(this.log, {this.failing = false});

  final List<String> log;
  final bool failing;
  Completer<void>? gate;

  @override
  int get sampleRate => 100;

  @override
  double get lengthScale => 1.0;

  @override
  Future<String> phonemize(String line) async {
    if (failing) throw StateError('broken model');
    return line == '...' ? '' : 'p:$line';
  }

  @override
  Future<Float32List> synthesize(String phonemes,
      {required double lengthScale}) async {
    log.add('render $phonemes x$lengthScale');
    await gate?.future;
    return Float32List((100 * lengthScale).round());
  }

  @override
  Future<void> close() async {}
}

/// Records each clip as given; [manual] keeps a clip playing until [finish].
class FakePlayback implements AudioPlayback {
  FakePlayback(this.log);

  final List<String> log;
  final played = <Clip>[];
  Completer<void>? _playing;
  var manual = false;

  @override
  Future<void> play(Clip clip) {
    played.add(clip);
    log.add('play ${clip.path.split('/').last.substring(0, 6)}');
    final playing = _playing = Completer<void>();
    if (!manual) playing.complete();
    return playing.future;
  }

  void finish() => _playing?.complete();

  @override
  Future<void> stop() async {
    log.add('stop playback');
    if (!(_playing?.isCompleted ?? true)) _playing!.complete();
  }

  @override
  Future<void> pause() async => log.add('pause playback');

  @override
  Future<void> resume() async => log.add('resume playback');
}

SpokenLine line(String text,
        {String language = 'de-DE', VoiceShape voice = VoiceShape.standard}) =>
    SpokenLine(
        text: text, language: language, speaker: RoleLineSpeaker('fox', voice));

void main() {
  late Directory dir;
  late List<String> log;
  late FakeEngine engine;
  late FakePlayback playback;
  var loads = 0;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('clips');
    log = [];
    engine = FakeEngine(log);
    playback = FakePlayback(log);
    loads = 0;
  });
  tearDown(() => dir.deleteSync(recursive: true));

  NeuralVoice voice(
          {NeuralEngine? using,
          Tempo tempo = Tempo.normal,
          Future<Tempo> Function()? tempos,
          Duration renderLimit = const Duration(seconds: 15)}) =>
      NeuralVoice(
        renderLimit: renderLimit,
        packs: OpenPacks(const [thorstenPack]),
        playback: playback,
        cache: () async => ClipCache(dir),
        load: (pack, files) async {
          loads++;
          return using ?? engine;
        },
        tempo: tempos ?? () async => tempo,
        encode: (samples, pitch, rate) async =>
            wavBytes(resample(samples, pitch), rate),
      );

  test('lists one app voice per pack', () async {
    expect(await voice().options(), [
      isA<VoiceOption>()
          .having((v) => v.id, 'id', 'app:de-thorsten-medium')
          .having((v) => v.app, 'app', isTrue)
          .having((v) => v.name, 'name', 'Thorsten'),
    ]);
  });

  test('prepares lines in order, loads the pack once, plays each clip',
      () async {
    final neural = voice();
    await neural.prepare([line('one'), line('two')]);
    await neural.speak(line('one'));
    await neural.speak(line('two'));
    expect(loads, 1);
    expect(log.where((l) => l.startsWith('render')),
        ['render p:one x1.0', 'render p:two x1.0']);
    expect(playback.played, hasLength(2));
    expect(playback.played.first.path, isNot(playback.played.last.path));
  });

  test('a clip is played as it is: the WAV the voice rendered', () async {
    final neural = voice();
    await neural
        .speak(line('one', voice: const VoiceShape(pitch: 1.3, speed: 1.0)));
    final clip = playback.played.single;
    expect(clip.format, ClipFormat.wav);
    final bytes = File(clip.path).readAsBytesSync();
    // Rendered 1.3× longer, resampled by 1.3: back to one second.
    expect((bytes.length - 44) ~/ 2, 100);
    expect(clip.duration, const Duration(seconds: 1));
  });

  test('role speed and the family tempo go into the length scale', () async {
    await voice(tempo: Tempo.faster)
        .speak(line('one', voice: const VoiceShape(pitch: 1.0, speed: 0.9)));
    final scale = 1.0 / (0.9 * Tempo.faster.factor);
    expect(log.first, 'render p:one x$scale');
  });

  test('a rendered line comes from the cache next time', () async {
    final neural = voice();
    await neural.speak(line('one'));
    await neural.stop();
    await neural.speak(line('one'));
    expect(log.where((l) => l.startsWith('render')), hasLength(1));
    expect(dir.listSync(), hasLength(1));
    expect(dir.listSync().single.path, isNot(contains('one')),
        reason: 'the text appears nowhere');
  });

  test('stop ends the clip and drops lines not yet rendered', () async {
    final neural = voice();
    engine.gate = Completer<void>();
    await neural.prepare([line('one'), line('two'), line('three')]);
    final speaking = neural.speak(line('one'));
    await pumpEventQueue();
    await neural.stop();
    await speaking; // completes at once
    engine.gate!.complete();
    await pumpEventQueue();
    expect(log.where((l) => l.startsWith('render')), ['render p:one x1.0']);
    expect(playback.played, isEmpty);
  });

  test('stop mid-clip completes the line', () async {
    final neural = voice();
    playback.manual = true;
    final speaking = neural.speak(line('one'));
    await pumpEventQueue();
    expect(playback.played, hasLength(1));
    await neural.stop();
    await speaking;
    expect(log.last, 'stop playback');
  });

  test('a line without words plays nothing', () async {
    await voice().speak(line('...'));
    expect(playback.played, isEmpty);
  });

  test('a broken model or a missing pack is VoiceUnavailable', () async {
    await expectLater(
        voice(using: FakeEngine(log, failing: true)).speak(line('x')),
        throwsA(isA<VoiceUnavailable>()));
    await expectLater(voice().speak(line('x', language: 'fr-FR')),
        throwsA(isA<VoiceUnavailable>()));
  });

  test('a new family tempo renders the line again', () async {
    var tempo = Tempo.normal;
    final neural = voice(tempos: () async => tempo);
    await neural.speak(line('one'));
    tempo = Tempo.slower;
    await neural.speak(line('one'));
    expect(log.where((l) => l.startsWith('render')), [
      'render p:one x1.0',
      'render p:one x${1.0 / Tempo.slower.factor}',
    ]);
  });

  test('a clip that takes too long is VoiceUnavailable', () async {
    final neural = voice(renderLimit: const Duration(milliseconds: 50));
    engine.gate = Completer<void>();
    await expectLater(
        neural.speak(line('one')), throwsA(isA<VoiceUnavailable>()));
    engine.gate!.complete();
  });

  test(
      'pause holds the clip and the render limit; resume goes on (plan player-pause)',
      () async {
    final neural = voice(renderLimit: const Duration(milliseconds: 50));
    engine.gate = Completer<void>();
    var ended = false;
    final speaking = neural.speak(line('one'))..then((_) => ended = true);
    await neural.pause();
    await neural.pause(); // a second pause does nothing
    expect(log.where((l) => l.endsWith('playback')), ['pause playback']);
    // Held well past the render limit: the own voice doesn't give up.
    await Future<void>.delayed(const Duration(milliseconds: 150));
    engine.gate!.complete();
    await pumpEventQueue();
    await neural.resume();
    await speaking;
    expect(ended, isTrue);
    expect(log.where((l) => l.endsWith('playback')),
        ['pause playback', 'resume playback']);
    expect(playback.played, hasLength(1));
  });
}
