// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import 'sample_script.dart';

void main() {
  bool valid(StoryScript script) => validateScript(script) is ValidScript;

  StoryScript edited(EditResult result) => switch (result) {
        Edited(:final script) => script,
        EditRefused() => fail('refused: $result'),
      };

  EditRefusal refused(EditResult result) => switch (result) {
        EditRefused(:final reason) => reason,
        Edited() => fail('was edited'),
      };

  group('linesWithPaths', () {
    test('lists a scene\'s lines in play order, the travel\'s first', () {
      final script = sampleScript();
      final meadow = linesWithPaths(script.scenes[0]);
      expect([
        for (final l in meadow) l.path
      ], [
        LinePath('meadow', [0]),
        LinePath('meadow', [2]),
        LinePath('meadow', [3]),
        LinePath('meadow', [4, 2]),
      ]);
      final woods = linesWithPaths(script.scenes[2]);
      expect([
        for (final l in woods) l.path
      ], [
        LinePath('woods', [0], travel: true),
        LinePath('woods', [1]),
        LinePath('woods', [3]),
      ]);
      for (final l in [...meadow, ...woods]) {
        expect(identical(lineAt(script, l.path), l.line), isTrue);
      }
    });

    test('lineAt is null for paths that name no line', () {
      final script = sampleScript();
      for (final path in [
        LinePath('nowhere', [0]),
        LinePath('meadow', [1]), // an enter step
        LinePath('meadow', [4]), // the together step itself
        LinePath('meadow', [4, 0]), // a move inside it
        LinePath('meadow', [4, 9]),
        LinePath('meadow', [99]),
        LinePath('meadow', [-1]),
        LinePath('meadow', []),
        LinePath('meadow', [4, 2, 0]),
        LinePath('meadow', [0], travel: true), // no travel there
        LinePath('woods', [5], travel: true),
      ]) {
        expect(lineAt(script, path), isNull, reason: '$path');
      }
    });

    test('paths are values', () {
      expect(LinePath('a', [1, 2]), LinePath('a', [1, 2]));
      expect(LinePath('a', [1, 2]).hashCode, LinePath('a', [1, 2]).hashCode);
      expect(LinePath('a', [1]), isNot(LinePath('a', [1], travel: true)));
      expect(LinePath('a', [1]), isNot(LinePath('b', [1])));
      expect(LinePath('a', [1]), isNot(LinePath('a', [1, 0])));
    });
  });

  group('setLineText', () {
    test(
        'changes only that line, in the timeline, a together step and a '
        'travel', () {
      final script = sampleScript();
      for (final path in [
        LinePath('meadow', [2]),
        LinePath('meadow', [4, 2]),
        LinePath('woods', [0], travel: true),
      ]) {
        final after = edited(setLineText(script, path, '  Hello there!  '));
        expect(lineAt(after, path)!.text, 'Hello there!');
        expect(lineAt(after, path)!.speaker, lineAt(script, path)!.speaker);
        expect(valid(after), isTrue);
        // Every other line is unchanged, the original too.
        for (final (i, scene) in after.scenes.indexed) {
          for (final l in linesWithPaths(scene)) {
            if (l.path == path) continue;
            expect(l.line.text, lineAt(script, l.path)!.text);
          }
          expect(scene.id, script.scenes[i].id);
          expect(scene.timeline.length, script.scenes[i].timeline.length);
        }
        expect(lineAt(script, path)!.text, isNot('Hello there!'));
      }
    });

    test('keeps the line\'s recording', () {
      final path = LinePath('meadow', [2]);
      final recorded =
          edited(attachRecording(sampleScript(), path, const ClipRef('r1')));
      final after = edited(setLineText(recorded, path, 'New words'));
      expect(lineAt(after, path)!.recording, const ClipRef('r1'));
    });

    test('keeps the travel\'s other fields and the scene\'s', () {
      final script = sampleScript();
      final after = edited(setLineText(
          script, LinePath('woods', [0], travel: true), 'Off we go'));
      final before = script.scenes[2], now = after.scenes[2];
      expect(now.transition, same(before.transition));
      expect(now.onStage, before.onStage);
      expect(now.travel!.screens, before.travel!.screens);
      expect(now.travel!.travellers, before.travel!.travellers);
      expect(now.travel!.duration, before.travel!.duration);
      expect(now.travel!.during[1], same(before.travel!.during[1]));
      expect(after.mood, script.mood);
      expect(after.style, script.style);
      expect(after.cast, script.cast);
    });

    test('refuses a blank text, a too long text and a path without a line', () {
      final script = sampleScript();
      final path = LinePath('meadow', [0]);
      expect(refused(setLineText(script, path, '   ')), EditRefusal.emptyText);
      expect(
          refused(setLineText(
              script, path, 'a' * (ScriptLimits.maxLineLength + 1))),
          EditRefusal.textTooLong);
      expect(refused(setLineText(script, LinePath('meadow', [1]), 'Hi')),
          EditRefusal.noSuchLine);
    });

    test('refuses a text that makes the story too long', () {
      // 45.8 s now; 120 more words take 48 s at speed 1.0: over 90 s.
      final result =
          setLineText(sampleScript(), LinePath('meadow', [0]), words(130));
      expect(refused(result), EditRefusal.breaksRule);
      expect((result as EditRefused).issues.map((i) => i.kind),
          [ScriptIssueKind.tooLong]);
    });

    test('a story already breaking a rule stays editable for other changes',
        () {
      // Too long already (stored under older limits): a shorter line is fine.
      final long = oneScene(timeline: [
        SayStep(const Narrator(), words(240)),
        SayStep(const Narrator(), words(5)),
      ]);
      expect(valid(long), isFalse);
      final after =
          edited(setLineText(long, LinePath('s', [1]), 'Short again.'));
      expect(lineAt(after, LinePath('s', [1]))!.text, 'Short again.');
    });
  });

  group('recordings', () {
    test('attach and remove a recording', () {
      final script = sampleScript();
      final path = LinePath('meadow', [4, 2]);
      final recorded =
          edited(attachRecording(script, path, const ClipRef('r1')));
      expect(lineAt(recorded, path)!.recording, const ClipRef('r1'));
      expect(lineAt(recorded, path)!.text, lineAt(script, path)!.text);
      expect(valid(recorded), isTrue);
      final again =
          edited(attachRecording(recorded, path, const ClipRef('r2')));
      expect(lineAt(again, path)!.recording, const ClipRef('r2'));
      final spoken = edited(removeRecording(again, path));
      expect(lineAt(spoken, path)!.recording, isNull);
      expect(valid(spoken), isTrue);
    });

    test('refuses a missing line and removing a recording that isn\'t there',
        () {
      final script = sampleScript();
      expect(
          refused(attachRecording(
              script, LinePath('meadow', [1]), const ClipRef('r'))),
          EditRefusal.noSuchLine);
      expect(refused(removeRecording(script, LinePath('meadow', [0]))),
          EditRefusal.noRecording);
      expect(refused(removeRecording(script, LinePath('x', [0]))),
          EditRefusal.noSuchLine);
    });
  });

  group('scriptFromScene', () {
    test('starts at the scene; a pan opens with the curtain', () {
      final script = sampleScript();
      final from1 = scriptFromScene(script, 1);
      expect([for (final s in from1.scenes) s.id], ['village', 'woods']);
      expect(from1.scenes.first.transition, isA<Curtain>());
      expect(script.scenes[1].transition, isA<Pan>());
      expect(valid(from1), isTrue);
      final from2 = scriptFromScene(script, 2);
      expect(from2.scenes.single.transition, isA<Fade>());
      expect(from2.scenes.single, same(script.scenes[2]));
      expect(scriptFromScene(script, 0).scenes, script.scenes);
      expect(() => scriptFromScene(script, 3), throwsRangeError);
    });
  });
}
