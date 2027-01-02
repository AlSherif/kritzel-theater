// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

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
      expect(story.marks, isEmpty);
      expect(story.basedOn, isNull);
      expect(story.brief, isNull);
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
      // The first scene's transition is a cut: the opening covers it (v5).
      expect(meadow.transition, isA<Cut>());
      expect(script.opening, Change.opening);
      expect(script.closing, Change.closing);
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
      expect(enter.from, StageDirection.right);
      expect(enter.scale, 1.0);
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

    test('every_feature_v3.json decodes to the version 3 values', () {
      final story = decodeStory(good('every_feature_v3.json'));
      expect(story.marks, [SystemMark.draft, SystemMark.sample]);
      expect(story.basedOn, const StoryId('s-first'));
      final brief = story.brief!;
      expect(brief.prompt, 'A cat and a dog find a rainbow.');
      expect(brief.ownLines, ownLinesOf(['Cat: Meow.', 'Narrator: The end.']));
      expect((brief.tone, brief.genre, brief.seed),
          ('funny', 'fairyTale', 'aNewFriend'));
      expect(brief.stageSets, const [StageSetId('set-1')]);
      expect(brief.figures, const [FigureRef('f-cat'), FigureRef('f-dog')]);
      final timeline = _script(story).scenes[0].timeline;
      final enter = timeline.whereType<EnterStep>().single;
      expect((enter.from, enter.scale), (StageDirection.up, 0.5));
      expect(timeline.whereType<ExitStep>().single.toward, StageDirection.down);
    });

    test('a brief with nothing chosen round-trips with its nulls', () {
      final json = good('minimal.json') as Map<String, Object?>;
      final empty = {
        'prompt': null,
        'ownLines': <Object?>[],
        'tone': null,
        'genre': null,
        'seed': null,
        'stageSets': <Object?>[],
        'figures': <Object?>[],
        'everyonePlays': false,
        'leftOut': <Object?>[],
      };
      (json['story'] as Map<String, Object?>)['brief'] = empty;
      final story = decodeStory(json);
      expect(story.brief!.prompt, isNull);
      expect(encodeStory(story), json);
    });

    test('an unknown tone, genre or seed id is kept as it is', () {
      final json = good('every_feature_v3.json') as Map<String, Object?>;
      final brief = (json['story'] as Map<String, Object?>)['brief']
          as Map<String, Object?>;
      brief['tone'] = 'retiredTone';
      expect(decodeStory(json).brief!.tone, 'retiredTone');
      expect(encodeStory(decodeStory(json)), json);
    });

    test('invalid_script.json loads; validateScript rejects it', () {
      final story = decodeStory(good('invalid_script.json'));
      final result = validateScript(_script(story));
      expect(result, isA<InvalidScript>());
      final kinds = (result as InvalidScript).issues.map((i) => i.kind);
      // Its first scene's pan became a cut in version 5 (the opening covers it).
      expect(kinds, contains(ScriptIssueKind.unknownRole));
      expect(kinds, isNot(contains(ScriptIssueKind.panWithoutPreviousScene)));
    });
  });

  group('what this version doesn\'t know is kept (ADR-0026)', () {
    test('unknown_parts.json keeps every unknown mark, mood, step and key', () {
      final story = decodeStory(good('unknown_parts.json'));
      expect(
          story.marks.map((m) => m.name), ['draft', 'one-picture', 'sample']);
      expect(story.documentExtras.values, {
        'exportedBy': {'app': 'kritzel-theater', 'build': 42}
      });
      expect(story.extras['lookPack'], 'night-market');
      expect(story.brief!.extras['hint'], 'made with one tap');
      // Format v8: an own line's and its speaking figure's unknown keys, and a speaker of a
      // kind this version doesn't know, whole.
      final lines = story.brief!.ownLines;
      expect(lines.first.extras['mood'], 'shy');
      expect((lines.first.speaker as FigureSpeaks).extras['pet'], true);
      final chorus = lines.last.speaker as OtherSpeaker;
      expect(chorus.kind, 'together');
      expect(chorus.rest.values.keys, ['figures', 'loud']);
      expect(chorus.figures, isEmpty);
      expect((story.content as ScriptedStory).extras.keys, ['pages']);
      final script = _script(story);
      // An unknown mood plays as the default and is kept as read.
      expect(script.mood, StoryMood.cheerful);
      expect(script.extras['mood'], 'dreamy');
      expect(script.extras['lighting'], {
        'ambient': 0.4,
        'lamps': [1, 2]
      });
      expect(script.cast[0].extras.keys, ['mouth']);
      expect(script.cast[0].voice.extras['accent'], 'soft');
      final scene = script.scenes[0];
      // Version 5 knows `look`: the version 4 value moved aside, kept and written back.
      expect(scene.extras['lookV4'], 'moonlit');
      expect(scene.look.weather, LookIds.sunny);
      expect(scene.transition.extras['easing'], 'bounce');
      expect(scene.onStage[0].extras['glow'], true);
      expect(scene.onStage[0].at.extras['z'], 0.1);
      expect(scene.backdrop.extras['filter'], 'sepia');
      final say = scene.timeline[0] as SayStep;
      expect(say.extras['emphasis'], 'loud');
      expect(say.speaker.extras['whisper'], true);
      final opaque = scene.timeline[1] as OpaqueStep;
      expect(opaque.type, 'mouthOpen');
      expect(opaque.json['wide'], true);
      final together = scene.timeline.whereType<TogetherStep>().single;
      expect(together.extras['sync'], 'start');
      expect((together.steps.last as OpaqueStep).type, 'sparkleTrail');
      final canvas = script.scenes[1].backdrop as CanvasBackdrop;
      expect(canvas.fill.extras['texture'], 'paper-grain');
      expect(script.scenes[3].travel!.extras['wobble'], 0.2);
    });

    test('an opaque step is valid and doesn\'t change the script\'s rules', () {
      final known =
          validateScript(_script(decodeStory(good('every_feature_v3.json'))));
      final withUnknown =
          validateScript(_script(decodeStory(good('unknown_parts.json'))));
      expect(withUnknown.runtimeType, known.runtimeType);
    });

    test('a known step that doesn\'t read is rejected in a version 8 document',
        () {
      final json = good('minimal.json') as Map<String, Object?>;
      final wait = _objects(json).firstWhere((o) => o['type'] == 'wait');
      wait['durationMs'] = 'long';
      expect(
          () => decodeStory(json),
          throwsA(_formatError(StoryFormatProblem.invalid,
              r'$.story.content.script.scenes[0].timeline[0].durationMs')));
    });

    test('a newer document reads as far as this version understands it', () {
      final json = good(newerFixture);
      final story = decodeStory(json);
      expect(story.newerFormatVersion, storyFormatVersion + 1);
      expect(story.madeByNewerVersion, isTrue);
      expect(story.marks.map((m) => m.name), ['favourite']);
      // A well-formed audience this version doesn't know is kept.
      expect(story.audience, const StoryAudience('grown-ups'));
      expect(story.audience.isKnown, isFalse);
      final script = _script(story);
      expect(script.style, StoryStyle.paper);
      // Closed lists outside steps fall back and keep their value (ADR-0026, rule 2a).
      expect(script.opening.kind, ChangeKind.fade);
      expect(script.opening.changeExtras['kind'], 'swirl');
      expect(script.look.season, const LookId('monsoon'));
      final look = script.scenes[0].look;
      expect(look.weather, const LookId('aurora'));
      expect(look.lightSources, LightSources.auto);
      expect(look.extras['lightSources'], 'candles');
      final timeline = script.scenes[0].timeline;
      expect(timeline[0], isA<WaitStep>());
      expect(timeline[0].extras['ease'], 'in');
      // A known step with a value this version doesn't know, and an unknown step: kept.
      expect((timeline[1] as OpaqueStep).json['effect'], 'sky:Aurora');
      expect((timeline[2] as OpaqueStep).type, 'dance');
      expect((timeline[3] as OpaqueStep).type, 'glow');
      expect(timeline[4], isA<WaitStep>());
      expect(validateScript(script), isA<ValidScript>());
      // Written back with its own version, never downgraded.
      expect(encodeStory(story), json);
    });

    test('a story of this version is not made by a newer one', () {
      expect(decodeStory(good('full.json')).madeByNewerVersion, isFalse);
    });
  });

  group('format v7 and v8', () {
    test('a story for the little ones round-trips with its audience', () {
      final every = decodeStory(good('every_feature.json'));
      final little = every.copyWith(audience: StoryAudience.little);
      final json = encodeStory(little);
      expect((json['story'] as Map)['audience'], 'little');
      expect(json['version'], storyFormatVersion);
      expect(decodeStory(jsonDecode(jsonEncode(json))).audience,
          StoryAudience.little);
    });

    test('the brief holds "Everyone plays" and who was left out (ADR-0035)',
        () {
      final story = decodeStory(good('every_feature_v8.json'));
      expect(story.brief!.everyonePlays, isTrue);
      expect(story.brief!.leftOut, const [FigureRef('f-dog')]);
      // Not asked: false and nobody left out.
      final plain = decodeStory(good('every_feature_v3.json')).brief!;
      expect(plain.everyonePlays, isFalse);
      expect(plain.leftOut, isEmpty);
    });

    test('a brief keeps a key it doesn\'t know (ADR-0026)', () {
      final json = good('every_feature_v8.json') as Map<String, Object?>;
      final brief = (json['story'] as Map<String, Object?>)['brief']
          as Map<String, Object?>;
      brief['understudies'] = ['f-owl'];
      final story = decodeStory(json);
      expect(story.brief!.extras['understudies'], ['f-owl']);
      expect(encodeStory(story), json);
    });

    test('every kind of speaker of an own line round-trips (ADR-0044)', () {
      final lines = decodeStory(good('every_feature_v8.json')).brief!.ownLines;
      expect(lines, everyTypeStory().brief!.ownLines);
      expect([for (final line in lines) line.speaker.kind],
          ['figure', 'oneOf', 'anyone', 'narrator']);
      final one = lines[0].speaker as FigureSpeaks;
      expect((one.name, one.ref), ('Cat', const FigureRef('f-cat')));
      // A figure known by name only has no ref: written as null.
      final several = lines[1].speaker as OneOfSpeaks;
      expect([for (final f in several.figures) f.ref],
          [const FigureRef('f-cat'), null]);
      final json = encodeStory(decodeStory(good('every_feature_v8.json')));
      final written =
          ((json['story'] as Map)['brief'] as Map)['ownLines'] as List;
      expect(written[1], {
        'speaker': {
          'kind': 'oneOf',
          'figures': [
            {'name': 'Cat', 'ref': 'f-cat'},
            {'name': 'Dog', 'ref': null},
          ],
        },
        'text': 'Look, a rainbow!',
      });
      expect(written[3], {
        'speaker': {'kind': 'narrator', 'figures': <Object?>[]},
        'text': 'The end.',
      });
    });

    test('a speaker of an unknown kind is kept whole and written back', () {
      final json = good('unknown_parts.json') as Map<String, Object?>;
      final story = decodeStory(json);
      expect(encodeStory(story), json);
    });

    test('an older version is not read: reported, never migrated', () {
      for (var version = 1; version < storyFormatVersion; version++) {
        final json = good('minimal.json') as Map<String, Object?>;
        json['version'] = version;
        expect(
            () => decodeStory(json),
            throwsA(
                _formatError(StoryFormatProblem.olderVersion, r'$.version')));
      }
    });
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

    test('keeps an unknown top-level key', () {
      final json = good('minimal.json') as Map<String, Object?>;
      json['extra'] = true;
      expect(decodeStory(json).documentExtras.values, {'extra': true});
      expect(encodeStory(decodeStory(json)), json);
    });

    test('keeps a non-identifier unknown key', () {
      final json = good('minimal.json') as Map<String, Object?>;
      (json['story'] as Map<String, Object?>)['two words'] = 1;
      expect(decodeStory(json).extras['two words'], 1);
      expect(encodeStory(decodeStory(json)), json);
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
      expect(effects.map((e) => e['colour']),
          ['#FFFFC94D', null, null, null, null, null, null, null]);
      expect(effects.map((e) => e['variant']),
          [null, null, 'lightning.forked', null, null, null, null, null]);
      expect(effects.map((e) => e['effect']), [
        'magic:sparkle',
        'weather:rain',
        'weather:thunder',
        'weather:rainbow',
        'light',
        'light:lamp:cold',
        'light',
        'weather:storm:sandstorm:far',
      ]);
      expect(effects[5]['source'],
          {'type': 'lightSource', 'kind': 'lamp', 'index': 1});
      expect(effects[5]['settings'], {'flicker': 'stutter', 'size': 0.4});
      expect(effects[6]['source'], {'type': 'ambient', 'id': 'sky'});
      expect(effects.last['at'], isNull);
      expect(effects.last['durationMs'], isNull);
      expect(effects.last.length, 11);
      expect(_objects(json).where((o) => o['type'] == 'stageEffectEnd').last,
          {'type': 'stageEffectEnd', 'effect': null, 'category': 'weather'});
      expect((json['story'] as Map)['audience'], 'family');
      final script = _objects(json).firstWhere((o) => o.containsKey('scenes'));
      expect(script.keys.toList(),
          ['mood', 'style', 'cast', 'scenes', 'look', 'opening', 'closing']);
      expect(scenes.first.keys.last, 'look');
      // A change is written as a fade of its pace with the change beside it (Decision 11).
      expect(scenes.elementAt(2)['transition'], {
        'type': 'fade',
        'durationMs': 1100,
        'change': {
          'kind': 'iris',
          'pace': 'normal',
          'colour': 'black',
          'edge': 'crisp',
          'at': {'x': 0.8, 'y': 0.8},
          'toward': null,
        },
      });
      expect(scenes.every((s) => s.containsKey('travel')), isTrue);
      final says = _objects(json).where((o) => o['type'] == 'say').toList();
      expect(says.map((s) => s['recording']), [null, 'm-1']);
      final story = json['story'] as Map<String, Object?>;
      expect(story['sources'], ['d-1', 'd-2']);
      expect(story['origin'], 'imported');
      expect(says.every((s) => s.containsKey('recording')), isTrue);
      // Marks sorted by name, apart from the tags.
      expect(story['marks'], ['draft', 'sample']);
      expect(story['tags'], ['a', 'b']);
      expect(story['basedOn'], 's-first');
      expect((story['brief'] as Map).keys, [
        'prompt',
        'ownLines',
        'tone',
        'genre',
        'seed',
        'stageSets',
        'figures',
        'everyonePlays',
        'leftOut',
      ]);
      final enters = _objects(json).where((o) => o['type'] == 'enter');
      expect(enters.map((e) => (e['from'], e['scale'], e['peek'])).take(2),
          [('left', 1.0, true), ('up', 0.5, false)]);
      final moves = _objects(json).where((o) => o['type'] == 'move');
      expect(moves.map((m) => (m['arc'], m['roll'])).take(2),
          [(0.0, false), (0.25, true)]);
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
      expect(durations.where((d) => d == null), hasLength(7));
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

    test('a story without brief, marks or based on writes them empty and null',
        () {
      final story = Story(
        id: const StoryId('s'),
        title: 't',
        language: 'en',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
        content: ScriptedStory(StoryScript(cast: const [], scenes: const [])),
      );
      final json = encodeStory(story)['story'] as Map<String, Object?>;
      expect(json['marks'], isEmpty);
      expect((json['basedOn'], json['brief']), (null, null));
      expect(json.containsKey('brief'), isTrue);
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
