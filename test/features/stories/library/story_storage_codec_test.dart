// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

import 'story_fixtures.dart';

Matcher _formatError(StoryFormatProblem problem, String path) =>
    isA<StoryFormatException>()
        .having((e) => e.problem, 'problem', problem)
        .having((e) => e.path, 'path', path);

StoryScript _script(Story story) => (story.content as ScriptedStory).script;

/// Every JSON object in [json], depth first.
Iterable<Map<String, Object?>> _objects(Object? json) sync* {
  if (json is Map<String, Object?>) {
    yield json;
    for (final v in json.values) {
      yield* _objects(v);
    }
  } else if (json is List<Object?>) {
    for (final v in json) {
      yield* _objects(v);
    }
  }
}

void main() {
  group('good fixtures', () {
    for (final name in goodFixtures) {
      test('$name round-trips: encode(decode(json)) equals the fixture', () {
        final json = good(name);
        expect(encodeStory(decodeStory(json)), json);
      });
    }

    test('full.json decodes to the expected values', () {
      final story = decodeStory(good('full.json'));
      expect(story.id, const StoryId('s-full'));
      expect(story.language, 'de');
      expect(story.tags, ['fox', 'hedgehog']);
      expect(story.createdAt, DateTime.utc(2026, 12, 8, 10));
      expect(story.createdAt.isUtc, isTrue);
      expect(story.updatedAt, DateTime.utc(2026, 12, 8, 10, 5, 30, 250));
      expect(story.sources, isEmpty);
      expect(story.origin, ResourceOrigin.madeHere);
      expect(story.figures.toList(), const [
        FigureRef('f-fox'),
        FigureRef('f-hedgehog'),
        FigureRef('f-tree'),
        FigureRef('f-house'),
        FigureRef('f-bush'),
      ]);

      final script = _script(story);
      expect(script.cast[1].voice.pitch, 0.8);
      final meadow = script.scenes[0];
      expect(meadow.transition, isA<Curtain>());
      expect(meadow.transition.duration, const Duration(seconds: 2));
      expect(meadow.travel, isNull);
      expect(meadow.onStage.single.at.x, isA<double>());
      expect(meadow.onStage.single.at.x, 0.3);
      final narrator = meadow.timeline[0] as SayStep;
      expect(narrator.speaker, isA<Narrator>());
      expect(narrator.recording, isNull);
      final fox = meadow.timeline[2] as SayStep;
      expect((fox.speaker as RoleSpeaker).role, const RoleId('fox'));
      expect(fox.recording, const ClipRef('m-hello'));
      final enter = meadow.timeline[1] as EnterStep;
      expect(enter.from, StageSide.right);
      expect(enter.duration, const Duration(milliseconds: 1500));
      expect((meadow.timeline[3] as TogetherStep).steps, hasLength(2));

      final village = script.scenes[1];
      expect((village.transition as Pan).toward, StageDirection.left);
      final canvas = village.backdrop as CanvasBackdrop;
      final gradient = canvas.fill as GradientFill;
      expect(gradient.topArgb, 0xFF87CEEB);
      expect(canvas.items[1].facing, Facing.left);
      expect(canvas.items[1].scale, isA<double>());
      expect((village.timeline[1] as ScaleStep).factor, 1.5);

      final travel = script.scenes[2].travel!;
      expect(travel.travellers, const [RoleId('fox')]);
      expect(travel.screens, 2);
      expect(travel.duration, const Duration(seconds: 6));
      expect((travel.during[1] as BounceStep).times, 3);
      expect(
          ((travel.tile as CanvasBackdrop).fill as SolidFill).argb, 0xFF228B22);
    });

    test('invalid_script.json loads; validateScript rejects it', () {
      final story = decodeStory(good('invalid_script.json'));
      final result = validateScript(_script(story));
      expect(result, isA<InvalidScript>());
      final kinds = (result as InvalidScript).issues.map((i) => i.kind);
      expect(
          kinds,
          containsAll([
            ScriptIssueKind.panWithoutPreviousScene,
            ScriptIssueKind.unknownRole
          ]));
    });
  });

  group('version 1 (migration to version 2)', () {
    for (final name in v1GoodFixtures) {
      test('$name migrates to the version 2 fixture of the same name', () {
        expect(encodeStory(decodeStory(good(name, version: 1))), good(name));
      });
    }

    test('every placed role journeys; old values and texts stay', () {
      final story = decodeStory(good('full.json', version: 1));
      expect(story.sources, isEmpty);
      expect(story.origin, ResourceOrigin.madeHere);
      final script = _script(story);
      expect(script.mood, StoryMood.cheerful);
      expect(script.style, StoryStyle.paper);
      for (final scene in script.scenes) {
        expect(scene.stageWish, isNull);
        for (final placement in scene.onStage) {
          expect(placement.scale, 1.0);
          expect(placement.figure, isNull);
        }
      }
      expect(script.scenes[2].travel!.travellers, const [RoleId('fox')]);
      expect(validateScript(script), isA<ValidScript>());
    });

    test('a role placed twice journeys once', () {
      final json = good('full.json', version: 1) as Map<String, Object?>;
      final woods = _objects(json).firstWhere((o) => o['id'] == 'woods');
      final onStage = woods['onStage'] as List<Object?>;
      onStage.add(onStage.first);
      final travel = _script(decodeStory(json)).scenes[2].travel!;
      expect(travel.travellers, const [RoleId('fox')]);
    });

    test('the migration leaves the given document as it is', () {
      final json = good('full.json', version: 1);
      final before = jsonEncode(json);
      decodeStory(json);
      expect(jsonEncode(json), before);
    });

    for (final MapEntry(key: name, value: (problem, path))
        in v1BadFixtures.entries) {
      test('$name is rejected: ${problem.name} at $path', () {
        expect(() => decodeStory(bad(name, version: 1)),
            throwsA(_formatError(problem, path)));
      });
    }
  });

  group('bad fixtures', () {
    for (final MapEntry(key: name, value: (problem, path))
        in badFixtures.entries) {
      test('$name is rejected: ${problem.name} at $path', () {
        expect(
            () => decodeStory(bad(name)), throwsA(_formatError(problem, path)));
      });
    }

    test('a count without fractional part (2.0) decodes as an integer', () {
      final json = bad('fractional_count.json') as Map<String, Object?>;
      final step = _objects(json).firstWhere((o) => o['type'] == 'bounce');
      step['times'] = 2.0;
      step['durationMs'] = 1000.0;
      final bounce =
          _script(decodeStory(json)).scenes[0].timeline[0] as BounceStep;
      expect(bounce.times, 2);
      expect(bounce.duration, const Duration(seconds: 1));
    });
  });

  group('decodeStory', () {
    test('rejects a missing or non-integer version as invalid', () {
      for (final version in ['1', 1.5, null]) {
        final json = good('minimal.json') as Map<String, Object?>;
        json['version'] = version;
        expect(() => decodeStory(json),
            throwsA(_formatError(StoryFormatProblem.invalid, r'$.version')));
      }
    });

    test('rejects version 0 as invalid', () {
      final json = good('minimal.json') as Map<String, Object?>;
      json['version'] = 0;
      expect(() => decodeStory(json),
          throwsA(_formatError(StoryFormatProblem.invalid, r'$.version')));
    });

    test('rejects an unknown top-level key at its path', () {
      final json = good('minimal.json') as Map<String, Object?>;
      json['extra'] = true;
      expect(() => decodeStory(json),
          throwsA(_formatError(StoryFormatProblem.invalid, r'$.extra')));
    });

    test('writes a non-identifier unknown key as a bracketed path', () {
      final json = good('minimal.json') as Map<String, Object?>;
      (json['story'] as Map<String, Object?>)['two words'] = 1;
      expect(
          () => decodeStory(json),
          throwsA(_formatError(
              StoryFormatProblem.invalid, r'$.story["two words"]')));
    });

    test('accepts lowercase colors', () {
      final json = good('minimal.json') as Map<String, Object?>;
      final fill = _objects(json).firstWhere((o) => o['type'] == 'solid');
      fill['color'] = '#ff00aa11';
      final backdrop = _script(decodeStory(json)).scenes[0].backdrop;
      expect(((backdrop as CanvasBackdrop).fill as SolidFill).argb, 0xFF00AA11);
    });

    test('messages contain no story text', () {
      final json = good('full.json') as Map<String, Object?>;
      const title = 'Der Fuchs und der Igel';
      const line = 'Hallo, Igel!';
      final say = _objects(json).firstWhere((o) => o['text'] == line);
      say['recording'] = 42;
      try {
        decodeStory(json);
        fail('expected a StoryFormatException');
      } on StoryFormatException catch (e) {
        expect(
            e.path, r'$.story.content.script.scenes[0].timeline[2].recording');
        for (final text in [e.message, e.toString()]) {
          expect(text, isNot(contains(title)));
          expect(text, isNot(contains(line)));
        }
      }
    });
  });

  group('encodeStory', () {
    test('a Dart-built story with every type round-trips through JSON text',
        () {
      final first = encodeStory(everyTypeStory());
      final again = encodeStory(decodeStory(jsonDecode(jsonEncode(first))));
      expect(again, first);
    });

    test('writes the envelope and every key, nulls included', () {
      final json = encodeStory(everyTypeStory());
      expect(json['format'], storyFormatId);
      expect(json['version'], storyFormatVersion);
      final scenes = _objects(json).where((o) => o.containsKey('timeline'));
      expect(scenes.map((s) => s['travel']),
          [isNull, isNull, isNotNull, isNotNull]);
      expect(scenes.map((s) => s['stageWish']),
          ['A rainbow over the hill', null, null, null]);
      final effects =
          _objects(json).where((o) => o['type'] == 'stageEffect').toList();
      expect(effects.map((e) => e['colour']), ['#FFFFC94D', null]);
      expect(effects.last['at'], isNull);
      expect(effects.last['durationMs'], isNull);
      expect(effects.last.length, 8);
      expect(scenes.every((s) => s.containsKey('travel')), isTrue);
      final says = _objects(json).where((o) => o['type'] == 'say').toList();
      expect(says.map((s) => s['recording']), [null, 'm-1']);
      final story = json['story'] as Map<String, Object?>;
      expect(story['sources'], ['d-1', 'd-2']);
      expect(story['origin'], 'imported');
      expect(says.every((s) => s.containsKey('recording')), isTrue);
    });

    test('writes ints for durations and counts, uppercase colors, Z dates', () {
      final json = encodeStory(everyTypeStory());
      final objects = _objects(json).toList();
      final durations = [
        for (final o in objects)
          if (o.containsKey('durationMs')) o['durationMs'],
      ];
      expect(durations, isNotEmpty);
      // A stage effect without its own duration writes null.
      expect(durations.nonNulls, everyElement(isA<int>()));
      expect(durations.where((d) => d == null), hasLength(1));
      for (final key in ['times', 'turns', 'screens']) {
        expect(objects.firstWhere((o) => o.containsKey(key))[key], isA<int>());
      }
      final gradient = objects.firstWhere((o) => o['type'] == 'gradient');
      expect(gradient['top'], '#80ABCDEF');
      expect(gradient['bottom'], '#00000001');
      final story = json['story'] as Map<String, Object?>;
      expect(story['createdAt'], '2026-12-08T09:30:15.123456Z');
      expect(story['updatedAt'], '2026-12-08T10:00:00.000Z');
    });

    test('stores dates as UTC', () {
      final local = DateTime(2026, 12, 8, 12);
      final story = Story(
        id: const StoryId('s'),
        title: 't',
        language: 'en',
        createdAt: local,
        updatedAt: local,
        content: ScriptedStory(StoryScript(cast: const [], scenes: const [])),
      );
      final json = encodeStory(story);
      expect((json['story'] as Map)['createdAt'], endsWith('Z'));
      final decoded = decodeStory(json);
      expect(decoded.createdAt.isUtc, isTrue);
      expect(decoded.createdAt, local.toUtc());
    });

    test('throws ArgumentError naming the path for a non-finite number', () {
      final story = Story(
        id: const StoryId('s'),
        title: 't',
        language: 'en',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
        content: ScriptedStory(StoryScript(cast: const [], scenes: [
          Scene(id: '1', onStage: const [
            Placement(role: RoleId('a'), at: StagePoint(double.nan, 0.5)),
          ]),
        ])),
      );
      expect(
          () => encodeStory(story),
          throwsA(isA<ArgumentError>().having((e) => e.name, 'name',
              r'$.story.content.script.scenes[0].onStage[0].at.x')));
    });
  });
}
