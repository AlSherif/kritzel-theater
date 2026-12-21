// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/hints/hints.dart';
import 'package:kritzel_theater/features/audio/playback/playback.dart';

import '../voices/voice_fakes.dart';

const home = HintLine('home', 'Play a story.');
const library = HintLine('library', 'Your library.');
const figures = HintLine('library.figures', 'Your figures.');

void main() {
  late CallLog log;
  late List<FakeVoice> voices;
  late InMemoryHintMemory memory;
  late SoundFocus focus;
  late ScreenHints hints;
  var manual = false;
  var failing = false;

  setUp(() {
    log = CallLog();
    voices = [];
    memory = InMemoryHintMemory();
    focus = SoundFocus();
    manual = false;
    failing = false;
    hints = ScreenHints(
      memory: memory,
      focus: focus,
      voice: () {
        final voice = FakeVoice(log, manual: manual, failing: failing);
        voices.add(voice);
        return voice;
      },
    );
  });

  bool shown() => true;

  test('plays a hint once by itself, as the narrator, in the given language',
      () async {
    expect(await hints.playFirstTime([home], 'de-DE', shown: shown), isTrue);
    expect(log.calls, ['speak Play a story.']);
    final line = voices.single.lines.single;
    expect(line.narrator, isTrue);
    expect(line.language, 'de-DE');
    expect(memory.heardIds, {'home'});
    expect(focus.holder, isNull, reason: 'released when done');

    expect(await hints.playFirstTime([home], 'de-DE', shown: shown), isFalse);
    expect(log.calls, ['speak Play a story.']);
  });

  test('a lead line plays first while it was not heard, then only the rest',
      () async {
    await hints.playFirstTime([library, figures], 'en-US', shown: shown);
    expect(log.calls, ['speak Your library.', 'speak Your figures.']);
    const stages = HintLine('library.stageSets', 'Your stage sets.');
    await hints.playFirstTime([library, stages], 'en-US', shown: shown);
    expect(log.calls.last, 'speak Your stage sets.');
    expect(log.calls.length, 3);
  });

  test('hints off: nothing by itself, the button still plays', () async {
    await memory.setHintsOn(false);
    expect(await hints.playFirstTime([home], 'en-US', shown: shown), isFalse);
    expect(log.calls, isEmpty);
    expect(memory.heardIds, isEmpty);

    await hints.play([home], 'en-US');
    expect(log.calls, ['speak Play a story.']);
  });

  test('play all again: forgetting makes each hint play once more', () async {
    await hints.playFirstTime([home], 'en-US', shown: shown);
    await memory.forgetAll();
    expect(await hints.playFirstTime([home], 'en-US', shown: shown), isTrue);
    expect(log.calls, ['speak Play a story.', 'speak Play a story.']);
  });

  test('a screen no longer shown plays nothing and stays unheard', () async {
    expect(await hints.playFirstTime([home], 'en-US', shown: () => false),
        isFalse);
    expect(log.calls, isEmpty);
    expect(memory.heardIds, isEmpty);
  });

  test('never starts while dictation, a recording or a show holds the focus',
      () async {
    for (final use in [SoundUse.dictation, SoundUse.recording, SoundUse.show]) {
      final claim = focus.claim(use);
      expect(await hints.playFirstTime([home], 'en-US', shown: shown), isFalse);
      claim.release();
    }
    expect(log.calls, isEmpty);
    expect(memory.heardIds, isEmpty, reason: 'it plays the next time');
  });

  test('stops at once when anything else claims the focus', () async {
    manual = true;
    final playing = hints.playFirstTime([home], 'en-US', shown: shown);
    await pumpEventQueue();
    expect(hints.isPlaying([home]), isTrue);
    expect(focus.holder?.use, SoundUse.hint);

    final dictation = focus.claim(SoundUse.dictation);
    await playing;
    expect(voices.single.stops, 1);
    expect(hints.isPlaying([home]), isFalse);
    expect(focus.holder, same(dictation),
        reason: 'the hint gives nothing back');
  });

  test('waits for another hint to end, then plays', () async {
    manual = true;
    final first = hints.playFirstTime([library], 'en-US', shown: shown);
    await pumpEventQueue();
    final second = hints.playFirstTime([home], 'en-US', shown: shown);
    await pumpEventQueue();
    expect(log.calls, ['speak Your library.']);

    voices.first.lines.single.done.complete();
    await first;
    await pumpEventQueue();
    expect(log.calls, ['speak Your library.', 'speak Play a story.']);
    voices.last.lines.single.done.complete();
    expect(await second, isTrue);
  });

  test('the button replaces a playing hint; stop only stops its own lines',
      () async {
    manual = true;
    final first = hints.play([library], 'en-US');
    await pumpEventQueue();
    final again = hints.play([home], 'en-US');
    await pumpEventQueue();
    await first;
    expect(voices.first.stops, 1);
    expect(hints.isPlaying([home]), isTrue);

    await hints.stop([library]);
    expect(hints.isPlaying([home]), isTrue);
    await hints.stop([home]);
    await again;
    expect(hints.isPlaying([home]), isFalse);
    expect(focus.holder, isNull);
  });

  test('a voice that cannot speak: no error, canSpeak turns false', () async {
    failing = true;
    expect(hints.canSpeak, isTrue);
    await hints.play([home], 'en-US');
    expect(hints.canSpeak, isFalse);
    expect(focus.holder, isNull);
    expect(await hints.playFirstTime([home], 'en-US', shown: shown), isFalse);
  });

  test('a tap tries again, and a hint spoken makes canSpeak true again',
      () async {
    failing = true;
    await hints.play([home], 'en-US');
    expect(hints.canSpeak, isFalse);
    failing = false;
    await hints.play([home], 'en-US');
    expect(hints.canSpeak, isTrue);
    expect(log.calls, ['speak Play a story.', 'speak Play a story.']);
  });

  test('a hint whose voice failed stays unheard', () async {
    failing = true;
    await hints.playFirstTime([library, home], 'en-US', shown: shown);
    expect(memory.heardIds, isEmpty, reason: 'it plays by itself next time');
  });

  test('a hint stopped before its end counts as heard', () async {
    manual = true;
    final playing = hints.playFirstTime([home], 'en-US', shown: shown);
    await pumpEventQueue();
    await hints.stop();
    await playing;
    expect(memory.heardIds, {'home'});
  });

  test('the button plays nothing into a dictation, a recording or a show',
      () async {
    for (final use in [SoundUse.dictation, SoundUse.recording, SoundUse.show]) {
      final claim = focus.claim(use);
      await hints.play([home], 'en-US');
      expect(focus.holder, same(claim), reason: '$use keeps the focus');
      claim.release();
    }
    expect(log.calls, isEmpty);
  });

  test('the all-heard memory of the tests never plays by itself', () async {
    final quiet = ScreenHints(
        memory: InMemoryHintMemory.allHeard(),
        focus: focus,
        voice: () => FakeVoice(log));
    expect(await quiet.playFirstTime([home], 'en-US', shown: shown), isFalse);
    expect(log.calls, isEmpty);
  });
}
