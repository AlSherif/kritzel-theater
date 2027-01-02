// SPDX-License-Identifier: AGPL-3.0-or-later

// Staging by reference (plan writer-pipeline, T3; LLM format 4): the stager names the play's
// lines and the app fills them in. On a fake gateway with the hand-written meadow answer
// (`test/fixtures/stories/llm/write_valid.json`), its lines turned into numbers: a valid
// staging, the one repair for a wrong reference, the fix-ups after it (a line twice, missing,
// unknown, a wrong speaker, a scene left out), a typed line, and the change round that only
// restages. No spoken word changes in any of them.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/stories/library/library.dart'
    show SentTextKind;
import 'package:kritzel_theater/features/stories/playwright/playwright_model.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/line_references.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_answer.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_instructions.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_mapping.dart';
import 'package:kritzel_theater/features/stories/writing/data/openrouter_script_author.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import '../../ai_access/support.dart' show ScriptedGateway;
import 'writing_fixtures.dart';

Map<String, Object?> _typed() => jsonDecode(
        File('test/fixtures/stories/llm/write_valid.json').readAsStringSync())
    as Map<String, Object?>;

/// The script the typed answer makes, and the play it says.
final StoryScript _script =
    mapWrittenStory(readStory(_typed()), meadowRequest()).script;
final Play _play = playOf(_script, title: 'Hoppel und der Ball');

/// The typed answer with its lines as numbers: a staging of [_play].
Map<String, Object?> _staged() {
  final answer = _typed();
  for (final (i, say) in _says(answer).indexed) {
    expect(say['text'], _play.lines[i].text);
    say['text'] = lineRef(i + 1);
  }
  return answer;
}

/// The `say` steps of [answer], in order, top-level and in groups.
List<Map<String, Object?>> _says(Map<String, Object?> answer) {
  final out = <Map<String, Object?>>[];
  void visit(Object? steps) {
    for (final step in steps as List) {
      final map = step as Map<String, Object?>;
      if (map['action'] == 'say') out.add(map);
      visit(map['parts'] ?? const <Object?>[]);
    }
  }

  for (final scene in answer['scenes']! as List) {
    visit((scene as Map)['steps']);
  }
  return out;
}

List<Object?> _steps(Map<String, Object?> answer, int scene) =>
    ((answer['scenes']! as List)[scene] as Map)['steps']! as List;

String _text(AiRequest request) =>
    request.parts.whereType<AiText>().map((t) => t.text).join();

List<String> _said(StoryScript script) => [
      for (final scene in script.scenes)
        for (final step in saidIn(scene)) step.text,
    ];

void main() {
  final lines = [for (final line in _play.lines) line.text];

  test('the fixture: a play of several lines in two scenes', () {
    expect(lines.length, greaterThan(3));
    expect(_play.scenes, hasLength(2));
    expect(_says(_staged()).map((s) => s['text']),
        [for (var n = 1; n <= lines.length; n++) 'L$n']);
    expect(spokenLinesKept(_play, _script), isTrue);
  });

  test('a staging with every line named once: one send, the lines filled in',
      () async {
    final gateway = ScriptedGateway([_staged()]);
    final story =
        await OpenRouterScriptAuthor(gateway).stage(meadowRequest(), _play);

    final request = gateway.requests.single;
    expect(request.slot, AiModelSlot.story);
    expect(request.instructions, contains(stageTask));
    expect(request.instructions, isNot(contains('You write')));
    expect(_text(request), contains('L1 Narrator: ${lines.first}'));
    // The play holds the wish: the stager isn't told it again, nor as a text of the family's.
    expect(_text(request), isNot(contains('The family asks for')));
    expect(request.outgoingText.map((t) => t.origin.kind),
        isNot(contains(SentTextKind.prompt)));
    expect(request.outgoingText.map((t) => t.origin.kind),
        contains(SentTextKind.playLine));

    expect(story.sends, 1);
    expect(story.title, 'Hoppel und der Ball');
    expect(validateScript(story.script), isA<ValidScript>());
    expect(_said(story.script), lines);
    expect(spokenLinesKept(_play, story.script), isTrue);
    expect(
        story.needs.keys.toSet().intersection(LineNeeds.references), isEmpty);
    // The answer is kept as the stager wrote it.
    expect(story.answer, _staged());
  });

  test('a line named twice and one left out: one repair, then all in place',
      () async {
    final wrong = _staged();
    final says = _says(wrong);
    says[1]['text'] = 'L1';
    final gateway = ScriptedGateway([wrong, _staged()]);
    final story =
        await OpenRouterScriptAuthor(gateway).stage(meadowRequest(), _play);

    expect(gateway.requests, hasLength(2));
    final repair = gateway.requests.last;
    expect(repair.instructions, contains(repairStageTask));
    expect(_text(repair), contains('L1 is named twice'));
    expect(_text(repair), contains('L2 is missing'));
    // The repair sends the answer as it was written: numbers, not words.
    expect(_text(repair), contains('"text":"L1"'));
    expect(story.sends, 2);
    expect(_said(story.script), lines);
    expect(
        story.needs.keys.toSet().intersection(LineNeeds.references), isEmpty);
  });

  test('still wrong after the repair: put right, counted, no word changed',
      () async {
    final wrong = _staged();
    final says = _says(wrong);
    says[1]['text'] = 'L1';
    says.last['text'] = 'L99';
    final gateway = ScriptedGateway([wrong, wrong]);
    final story =
        await OpenRouterScriptAuthor(gateway).stage(meadowRequest(), _play);

    expect(gateway.requests, hasLength(2));
    expect(_said(story.script), lines);
    expect(spokenLinesKept(_play, story.script), isTrue);
    expect(story.needs[LineNeeds.twice], 1);
    expect(story.needs[LineNeeds.unknown], 1);
    expect(story.needs[LineNeeds.missing], 2);
    expect(validateScript(story.script), isA<ValidScript>());
  });

  group('resolveLines', () {
    test('a typed line and a number with words after it are the line', () {
      final answer = _staged();
      final says = _says(answer);
      says[0]['text'] = lines[0];
      says[1]['text'] = 'L2: ${lines[1]}';
      final resolved = resolveLines(answer, _play);
      expect(resolved.wrong, isFalse);
      expect(resolved.problems, isEmpty);
      expect(_says(resolved.answer).map((s) => s['text']), lines);
      expect(resolved.answer['title'], _play.title);
    });

    test('lines out of order are reported and said in the play\'s order again',
        () {
      final answer = _staged();
      final says = _says(answer);
      final (a, b) = (says[0]['text'], says[1]['text']);
      says[0]['text'] = b;
      says[1]['text'] = a;
      final resolved = resolveLines(answer, _play);
      expect(resolved.needs[LineNeeds.order], 1);
      expect(resolved.problems.single, contains('keep the play\'s order'));
      expect(_says(resolved.answer).map((s) => s['text']), lines);
      // Each line by its own speaker, as the stager gave it.
      final (:script, mapped: _) =
          mapWrittenStory(readStory(resolved.answer), meadowRequest());
      expect(spokenLinesKept(_play, script), isTrue);
      expect([
        for (final scene in script.scenes)
          for (final step in saidIn(scene)) step.speaker.runtimeType,
      ], [
        for (final scene in _script.scenes)
          for (final step in saidIn(scene)) step.speaker.runtimeType,
      ]);
    });

    test('a number too long to be one names no line', () {
      final answer = _staged();
      _says(answer)[0]['text'] = 'L99999999999999999999';
      final resolved = resolveLines(answer, _play);
      expect(resolved.needs[LineNeeds.unknown], 1);
      expect(resolved.needs[LineNeeds.missing], 1);
      expect(_says(resolved.answer).map((s) => s['text']), lines);
    });

    test(
        'a narrator\'s line given to a role is the narrator\'s; a figure\'s '
        'line goes to the role most of its lines have', () {
      final answer = _staged();
      final says = _says(answer);
      final narrated = [
        for (final (i, line) in _play.lines.indexed)
          if (line.speaker == null) i,
      ];
      final spoken = [
        for (final (i, line) in _play.lines.indexed)
          if (line.speaker != null) i,
      ];
      says[narrated.first]['who'] = 'hoppel';
      final resolved = resolveLines(answer, _play);
      expect(_says(resolved.answer)[narrated.first]['who'], 'narrator');
      expect(resolved.needs[LineNeeds.narrator], 1);
      expect(resolved.wrong, isFalse);
      // Every figure's line keeps its role.
      for (final i in spoken) {
        expect(_says(resolved.answer)[i]['who'], _says(_staged())[i]['who']);
      }
    });

    test('a missing line goes back after the line before it, in its scene', () {
      final answer = _staged();
      // The last line of scene 1 and the first of scene 2 are left out.
      final first = _play.scenes.first.whereType<PlayLine>().length;
      for (final scene in [0, 1]) {
        _steps(answer, scene).removeWhere((s) =>
            s is Map &&
            s['action'] == 'say' &&
            (s['text'] == 'L$first' || s['text'] == 'L${first + 1}'));
      }
      // (They may stand inside a group: take them out there too.)
      final before = _says(answer).length;
      final resolved = resolveLines(answer, _play);
      expect(_says(resolved.answer).map((s) => s['text']), lines);
      expect(resolved.needs[LineNeeds.missing], lines.length - before);
      final sceneOne = [
        for (final s in _says({
          'scenes': [(resolved.answer['scenes']! as List).first]
        }))
          s['text'],
      ];
      expect(sceneOne, lines.take(first));
    });

    test('an answer without scenes gets no lines (the check then blocks)', () {
      final resolved =
          resolveLines({'title': 'x', 'scenes': <Object?>[]}, _play);
      expect(resolved.answer['scenes'], isEmpty);
      expect(resolved.needs, isEmpty);
    });
  });

  group(
      'a figure painted into the picture is given lines (ADR-0015, the reversal)',
      () {
    // The tree is fixed with "makes sounds" off: painted into screen a's flat image.
    final request = meadowRequest();
    final tree = request.figures
        .firstWhere((f) => f.ref == const FigureRef('tree'))
        .alias;
    const words = 'Ich habe ihn rollen sehen.';

    // The typed answer with the tree cast, on stage in scene 1 and saying [words] there.
    Map<String, Object?> typedWithTree() {
      final answer = _typed();
      (answer['cast']! as List).add(
          {'role': 'baum', 'name': 'Baum', 'figure': tree, 'voice': 'deep'});
      final scene = (answer['scenes']! as List).first as Map;
      (scene['start']! as List).add({
        'role': 'baum',
        'figure': tree,
        'x': 0.8,
        'y': 0.9,
        'size': 1,
        'looks': 'left',
      });
      (scene['steps']! as List).add({
        'action': 'say',
        'who': 'baum',
        'text': words,
        'x': 0,
        'y': 0,
        'side': 'none',
        'seconds': 0,
        'amount': 0,
        'parts': <Object?>[],
      });
      return answer;
    }

    final script = mapWrittenStory(readStory(typedWithTree()), request).script;
    final play = playOf(script, title: 'Hoppel und der Ball');

    Map<String, Object?> staged() {
      final answer = typedWithTree();
      for (final (i, say) in _says(answer).indexed) {
        say['text'] = lineRef(i + 1);
      }
      return answer;
    }

    test('cast by the stager: a valid script, its line said by its role', () {
      expect(play.lines.where((l) => l.speaker == 'Baum').single.text, words);
      expect(validateScript(script), isA<ValidScript>());
      final resolved = resolveLines(staged(), play);
      expect(resolved.needs, isEmpty);
      expect(resolved.problems, isEmpty);
      final say = _says(resolved.answer).singleWhere((s) => s['text'] == words);
      expect(say['who'], 'baum');
      final again = mapWrittenStory(readStory(resolved.answer), request).script;
      expect(validateScript(again), isA<ValidScript>());
      expect(_said(again), [for (final line in play.lines) line.text]);
      // The review asks the family whether the tree leaves the background.
      expect(figuresTakenFromBackground(again, request).map((f) => f.figure),
          [const FigureRef('tree')]);
    });

    test('not cast by the stager: the narrator says its line, none is lost',
        () {
      final answer = staged();
      (answer['cast']! as List).removeLast();
      final scene = (answer['scenes']! as List).first as Map;
      (scene['start']! as List).removeLast();
      _says(answer).singleWhere((s) => s['who'] == 'baum')['who'] = 'narrator';
      final resolved = resolveLines(answer, play);
      expect(_says(resolved.answer).map((s) => s['text']),
          [for (final line in play.lines) line.text]);
      final say = _says(resolved.answer).singleWhere((s) => s['text'] == words);
      expect(say['who'], 'narrator');
      expect(resolved.needs[LineNeeds.noRole], 1);
      // The stager is asked to cast the figure.
      expect(resolved.problems.single, contains('said by "Baum" in the play'));
      final told = mapWrittenStory(readStory(resolved.answer), request).script;
      expect(validateScript(told), isA<ValidScript>());
    });
  });

  test('a scene the stager left out: its lines are put back, none is lost', () {
    final answer = _staged();
    (answer['scenes']! as List).removeLast();
    final resolved = resolveLines(answer, _play);
    expect(_says(resolved.answer).map((s) => s['text']), lines);
    expect(resolved.wrong, isTrue);
  });

  group('the change round that only restages', () {
    const changes = [ChangeRequest('scene_2', 'Make it night.')];

    /// The whole staging again, scene 2 at night.
    Map<String, Object?> restaged() {
      final answer = _staged();
      final scenes = answer['scenes']! as List;
      scenes[1] = {...scenes[1] as Map<String, Object?>, 'look': 'clear night'};
      return answer;
    }

    test('reruns the stage step with the staging so far and the changes',
        () async {
      final gateway = ScriptedGateway([restaged()]);
      final story = await OpenRouterScriptAuthor(gateway).change(
          meadowRequest(), _script, changes,
          title: 'Der Ball ist weg', play: _play);

      final request = gateway.requests.single;
      expect(request.instructions, contains(stageTask));
      expect(request.instructions, contains(stageChangeTask));
      expect(_text(request), contains('L1 Narrator: ${lines.first}'));
      expect(_text(request), contains('The staging so far:'));
      // The staging so far names no line and no step.
      final soFar = _text(request).split('The staging so far:').last;
      expect(soFar, isNot(contains('"steps"')));
      expect(soFar, contains('- Scene 2: Make it night.'));
      expect(request.outgoingText.map((t) => t.origin.kind),
          contains(SentTextKind.changeRequest));

      expect(_said(story.script), lines);
      // The story keeps its title.
      expect(story.title, 'Der Ball ist weg');
      expect(story.script.scenes[1].look.time.id, 'night');
      expect(story.script.scenes[0].look.time.id, isNot('night'));
    });

    test('a wrong reference is repaired with the changes in the repair',
        () async {
      final wrong = restaged();
      _says(wrong).last['text'] = 'L1';
      final gateway = ScriptedGateway([wrong, restaged()]);
      final story = await OpenRouterScriptAuthor(gateway).change(
          meadowRequest(), _script, changes,
          title: 'Der Ball ist weg', play: _play);
      expect(gateway.requests, hasLength(2));
      expect(gateway.requests.last.instructions, contains(repairStageTask));
      expect(_text(gateway.requests.last), contains('Make it night.'));
      expect(_said(story.script), lines);
      expect(story.sends, 2);
    });
  });

  test('which change is a staging change (Decision 6)', () {
    for (final text in [
      'Make it night.',
      'Es soll regnen',
      'Der Hase soll größer sein',
      'more light from the left',
      'Mit Musik und Glitzer',
      'snow in the second scene',
    ]) {
      expect(isStagingRequest(text), isTrue, reason: text);
    }
    for (final text in [
      'The rabbit should say hello',
      'Der Hase soll am Ende den Ball finden',
      'Make it funnier',
      'Mach es spannender',
      'The owl says "Good night"',
      'A different ending in the rain',
      'something else',
      'The ball is in the dark cave behind the tree',
      // A word that only begins like a staging word, and a story wish that names a time.
      'hello',
      'Start at the window',
      'On Sunday',
      'Morgen hat der Hase Geburtstag',
      '',
    ]) {
      expect(isStagingRequest(text), isFalse, reason: text);
    }
    expect(
        isStagingChange(const [
          ChangeRequest(null, 'Make it night.'),
          ChangeRequest('scene_1', 'Make it funnier'),
        ]),
        isFalse);
    expect(isStagingChange(const []), isFalse);
  });

  test(
      'the play of a script round-trips its lines; a stage wish is its '
      'scene\'s stage business', () {
    expect(_play.lines.where((l) => l.speaker == null), isNotEmpty);
    expect(_play.lines.map((l) => l.speaker).nonNulls.toSet(),
        containsAll(['Hoppel', 'Mimi']));
    expect(_play.scenes[1].first, isA<StageBusiness>());
    final again = playOf(_script, title: 'x');
    expect(again.lines, _play.lines);
  });
}
