// SPDX-License-Identifier: AGPL-3.0-or-later

// The writer's effect words (plan script-author, Decision 15; grown from the story spike's
// dry run; LLM format 3, plan effects-round-2, T10): effect texts are read by the theater's
// effect vocabulary; a free text that ends lasting weather maps to its end step, only the
// weather of its own clause and only where a word says it ends; states fold into the scene's
// look, changes are steps; strength, speed, place, tint and source words reach the step; an
// unknown id is kept and reported, an unread word kept in `more` and reported.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/ai_wishes/ai_wishes_model.dart'
    show AiWishKind;
import 'package:kritzel_theater/features/stories/script/script.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_answer.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_format.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/effect_mapping.dart'
    show effectEndStepsOf;
import 'package:kritzel_theater/features/stories/writing/data/llm/staging_mapping.dart'
    show readTransition;
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_mapping.dart';

import 'look_vocabulary_fixture.dart'
    show shippedLookCatalog, shippedLookChoices;
import '../playwright/craft_deck_fixture.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';
import 'writing_fixtures.dart';

Map<String, Object?> _effect(String text) => {
      'action': 'effect',
      'who': 'stage',
      'text': text,
      'x': 0,
      'y': 0,
      'side': 'none',
      'seconds': 0,
      'amount': 0,
      'parts': const [],
    };

Map<String, Object?> _say(String text) =>
    {..._effect(''), 'action': 'say', 'who': 'narrator', 'text': text};

/// A one-scene story with the cat on stage and [steps], mapped over the meadow.
({StoryScript script, MappedAnswer mapped}) _scene(
        List<Map<String, Object?>> steps,
        {String look = 'clear day',
        StoryRequest? request}) =>
    mapWrittenStory(
        readStory({
          'title': 'Wiese',
          'mood': 'calm',
          'look': 'paper',
          'outline': const [],
          'cast': const [
            {'role': 'cat', 'name': 'Katze', 'figure': 'f1', 'voice': 'normal'},
          ],
          'scenes': [
            {
              'scene': 1,
              'id': '',
              'place': 'p1',
              'transition': 'fade',
              'look': look,
              'journey': false,
              'start': const [
                {
                  'role': 'cat',
                  'figure': 'f1',
                  'x': 0.3,
                  'y': 0.8,
                  'size': 0,
                  'looks': 'right'
                },
              ],
              'steps': steps,
              'stageWish': '',
            },
          ],
        }),
        request ?? meadowRequest());

/// The meadow request with the shipped looks.
StoryRequest _lookRequest() => switch (buildStoryRequest(meadowBrief(),
        deck: shippedCraftDeck,
        language: 'de',
        stageSets: [meadowSet()],
        facts: meadowFacts,
        looks: shippedLookChoices,
        effects: shippedLookCatalog.writerEffects)) {
      StoryRequestReady(:final request) => request,
      StoryRequestTooMuch() => throw StateError('too much'),
    };

List<TimelineStep> _timeline(({StoryScript script, MappedAnswer mapped}) m) =>
    m.script.scenes.single.timeline;

/// [step]'s fields as text (the effect steps have no value equality).
String _described(TimelineStep step) => switch (step) {
      StageEffectStep() => 'stage ${step.effect.id} ${step.target} '
          '${step.strength} ${step.duration} ${step.source} ${step.settings}',
      FigureEffectStep() => 'figure ${step.role} ${step.effect.id} '
          '${step.strength} ${step.duration} ${step.settings}',
      StageEffectEnd() => 'end ${step.effect?.id} ${step.category}',
      _ => '$step',
    };

void main() {
  test('a stage effect that ends the weather maps to its end step', () {
    final (:script, :mapped) = _scene([
      _effect('rain starts'),
      _say('Es regnet!'),
      _effect('rain stops'),
      _effect('rain starts'),
      _effect('rain stops, sun shines bright'),
      _effect('Der Regen hört auf'),
      _effect('rainbow'),
      {..._effect('rain'), 'action': 'end'},
      {..._effect('weather'), 'action': 'end'},
      {..._effect('all'), 'action': 'end'},
    ]);
    expect(mapped.problems, isEmpty);
    expect(validateScript(script), isA<ValidScript>());
    expect(
        [
          for (final step in script.scenes.single.timeline)
            switch (step) {
              StageEffectStep(:final effect) => 'play ${effect.id}',
              StageEffectEnd(:final effect, :final category) =>
                'end ${effect?.id ?? category}',
              _ => null,
            },
        ].nonNulls,
        [
          'play weather:rain',
          'end weather:rain',
          'play weather:rain',
          'end weather:rain',
          'play light:sun',
          'end weather:rain',
          'play weather:rainbow',
          'end weather:rain',
          'end weather',
          'end null',
        ]);
    expect(script.scenes.single.stageWish, isNull);
  });

  test('an end names only the weather of its own clause', () {
    final v = shippedLookCatalog.writerEffects;
    List<String> ends(String effect) => [
          for (final end in stageEffectEndsOf(effect, v).ends)
            end.effect?.id ?? 'category ${end.category}',
        ];
    expect(ends('the rain is over'), ['weather:rain']);
    expect(ends('Der Schnee ist vorbei und der Wind hört auf'),
        ['weather:snow', 'weather:wind']);
    expect(ends('the clouds go away and rain starts'), ['weather:clouds']);
    expect(stageEffectEndsOf('the clouds go away and rain starts', v).rest,
        'rain starts');
    expect(ends('the rain stops and snow starts'), ['weather:rain']);
    expect(ends('the storm is over'), ['weather:storm']);
    for (final starts in [
      'the sun comes back',
      'Es regnet auf den Weg',
      'In the end, rain falls',
    ]) {
      expect(ends(starts), isEmpty, reason: starts);
      expect(stageEffectEndsOf(starts, v).rest, starts);
    }
    expect(effectEndsIn('rain and wind', v).map((e) => e.effect?.id),
        ['weather:rain', 'weather:wind']);
    expect(effectEndsIn('light', v).single.category, 'light');
    expect(effectEndsIn('all', v), isEmpty);
    // A change of light ends only the change (code review: it used to end everything); a
    // state ends nothing.
    expect(effectEndsIn('transition:sunset', v).single.category, 'transition');
    expect(effectEndStepsOf('transition:day-to-night', v),
        [const StageEffectEnd(category: 'transition')]);
    expect(effectEndStepsOf('time:evening', v), isEmpty);
    expect(effectEndStepsOf('all', v), [const StageEffectEnd()]);
  });

  test('storms resolve by their words, German and English', () {
    for (final (text, id) in [
      ('thunderstorm', 'weather:storm:thunder'),
      ('ein Gewitter', 'weather:storm:thunder'),
      ('a storm', 'weather:storm'),
      ('Sturm', 'weather:storm'),
      ('blizzard', 'weather:storm:snow'),
      ('cloudburst', 'weather:rain:downpour'),
      ('weather:storm:hail', 'weather:storm:hail'),
    ]) {
      final step = _timeline(_scene([_effect(text)])).single;
      expect((step as StageEffectStep).effect.id, id, reason: text);
    }
  });

  test(
      'states fold into the scene look before the first line; changes are steps',
      () {
    // "evening" is a steady sunset light for the scene.
    var m = _scene([_effect('time:evening'), _say('Abend.')]);
    expect(m.script.scenes.single.look.time, const LookId('sunset'));
    expect(_timeline(m).whereType<LookStep>(), isEmpty);
    m = _scene([_effect('am Abend'), _say('Abend.')]);
    expect(m.script.scenes.single.look.time, const LookId('sunset'));
    m = _scene([_effect('dark:room'), _say('Dunkel.')]);
    expect(m.script.scenes.single.look.time, const LookId('darkRoom'));
    // After a line, a state is a look step.
    m = _scene([_say('Tag.'), _effect('night')]);
    expect(m.script.scenes.single.look.time, LookIds.day);
    expect((_timeline(m).last as LookStep).time, LookIds.night);
    // Changes of light are effects.
    for (final (text, id) in [
      ('night falls', 'transition:day-to-night'),
      ('Es wird Nacht', 'transition:day-to-night'),
      ('the lights go out', 'transition:lights-out'),
      ('die Lichter gehen aus', 'transition:lights-out'),
      ('the sun sets', 'transition:sunset'),
    ]) {
      final steps = _timeline(_scene([_say('Hallo.'), _effect(text)]));
      expect((steps.last as StageEffectStep).effect.id, id, reason: text);
    }
    // A look's own words name states too.
    expect(_scene([], look: 'clear evening').script.scenes.single.look.time,
        const LookId('sunset'));
    expect(_scene([], look: 'clear dark:room').script.scenes.single.look.time,
        const LookId('darkRoom'));
  });

  test(
      'light presets, tints, sources, strength, speed and place reach the step',
      () {
    final steps = _timeline(_scene([
      _effect('light:lamp cold flickering lightsource:lamp'),
      _effect('light red stutter lightsource:scene'),
      {..._effect('weather:rain strong slowly left'), 'seconds': 0},
      {..._effect('magic:sparkle golden'), 'who': 'cat', 'strength': 'soft'},
      _effect('shadow:area ground'),
      {..._effect('figure:float'), 'who': 'cat', 'seconds': 3},
    ]));
    final lamp = steps[0] as StageEffectStep;
    expect(lamp.effect.id, 'light:lamp');
    expect(lamp.settings.word('tint'), 'cold');
    expect(lamp.settings.word('flicker'), 'normal');
    expect(lamp.source, const LightSourceTarget(LookId('lamp')));
    expect(lamp.settings.values.containsKey('source'), isFalse);
    final red = steps[1] as StageEffectStep;
    expect(red.settings.word('tint'), 'red');
    expect(red.settings.word('flicker'), 'stutter');
    expect(red.source, AmbientSource.scene);
    final rain = steps[2] as StageEffectStep;
    expect(rain.strength, 0.9);
    expect(rain.direction, 180);
    final sparkle = steps[3] as StageEffectStep;
    expect(sparkle.target, const RoleId('cat'));
    expect(sparkle.strength, 0.3);
    expect(sparkle.settings.word('tint'), 'golden');
    expect((steps[4] as StageEffectStep).settings.word('region'), 'ground');
    final float = steps[5] as FigureEffectStep;
    expect(float.effect.id, 'figure:float');
    expect(float.duration, const Duration(seconds: 3));
  });

  test('the new times, pitch black and an unknown time (plan writer-lights)',
      () {
    final request = _lookRequest();
    LookId timeOf(String look) =>
        _scene([], look: look, request: request).script.scenes.single.look.time;
    for (final id in [
      'dawn',
      'morning',
      'noon',
      'afternoon',
      'goldenHour',
      'blueHour',
      'dusk',
      'pitchBlack',
    ]) {
      expect(timeOf('clear $id'), LookId(id), reason: id);
    }
    // Their steady states, as ids and as words.
    for (final (word, id) in [
      ('time:dawn', 'dawn'),
      ('time:morning', 'morning'),
      ('time:noon', 'noon'),
      ('time:afternoon', 'afternoon'),
      ('time:golden-hour', 'goldenHour'),
      ('time:goldenHour', 'goldenHour'),
      ('time:blue-hour', 'blueHour'),
      ('time:dusk', 'dusk'),
      ('dark:pitch-black', 'pitchBlack'),
      ('time:sunrise', 'sunrise'),
      ('time:evening', 'sunset'),
    ]) {
      expect(timeOf('clear $word'), LookId(id), reason: word);
      final m = _scene([_effect(word), _say('Hallo.')]);
      expect(m.script.scenes.single.look.time, LookId(id), reason: word);
    }
    // An unknown time id is kept as written and named (ADR-0026).
    final unknown = _scene([], look: 'clear time:teaTime', request: request);
    expect(unknown.script.scenes.single.look.time, const LookId('teaTime'));
    expect(unknownLookIds(unknown.script, request.looks), isNotEmpty);
  });

  test('a light\'s words are read on lights only (plan writer-lights)', () {
    // "from <role>" is the source of a light, a plain word of any other effect.
    var step = _timeline(_scene([_effect('light:lamp warm from cat')])).single
        as StageEffectStep;
    expect(step.source, const RoleTarget(RoleId('cat')));
    step = _timeline(_scene([_effect('weather:wind from window')])).single
        as StageEffectStep;
    expect(step.source, isNull);
    expect(
        step.settings.values.values.join(' '), isNot(contains('lightsource')));
    // "from sky" and "from scene" are the ambient sources.
    step = _timeline(_scene([_effect('light:warm from sky')])).single
        as StageEffectStep;
    expect(step.source, AmbientSource.sky);
    // A Kelvin with its K, alone or after the setting's name.
    for (final text in [
      'light:lamp 2800K',
      'light:lamp kelvin 2800K',
      'light:lamp kelvin:2800K',
    ]) {
      final m = _scene([_effect(text)]);
      step = _timeline(m).single as StageEffectStep;
      expect(step.settings.number('kelvin'), 2800, reason: text);
      expect(step.settings.values.containsKey('more'), isFalse, reason: text);
    }
    // A torch with a Kelvin and a visible beam stays a light effect: a directed light
    // holds neither its kind nor its numbers.
    step = _timeline(_scene([
      {
        ..._effect('light:torch beam visible 6000K from cat'),
        'who': 'cat',
      },
    ])).single as StageEffectStep;
    expect(step.effect.id, 'light:torch');
    expect(step.settings.number('kelvin'), 6000);
    expect(step.source, const RoleTarget(RoleId('cat')));
  });

  test('a wipe "from right" goes toward the left; filler words are no wishes',
      () {
    final from = readTransition('paperWipe normal night soft from right')!;
    expect(from.toward, 'left');
    expect(from.unknown, isEmpty);
    final to = readTransition('paperWipe quick paper crisp toward left')!;
    expect(to.toward, 'left');
    expect(to.unknown, isEmpty);
    expect(
        readTransition('iris slow night dreamy sparkly')!.unknown, ['sparkly']);
  });

  test('kelvin, from, radius, beam, side and patch reach the step', () {
    final steps = _timeline(_scene([
      _effect('light:lamp warm from left kelvin 2800 lightsource:lamp'),
      _effect('light:sun side from:right'),
      _effect('light:window patch 3200K radius 0.4 lightsource:window'),
      _effect('light:torch beam visible from cat'),
      _effect('light:cool from above'),
      _effect('light:lamp von links'),
      _effect('light:lightning'),
    ]));
    final lamp = steps[0] as StageEffectStep;
    expect(lamp.settings.word('from'), 'left');
    expect(lamp.settings.number('kelvin'), 2800);
    expect(lamp.source, const LightSourceTarget(LookId('lamp')));
    final sun = steps[1] as StageEffectStep;
    expect(sun.settings.word('shape'), 'side');
    expect(sun.settings.word('from'), 'right');
    final window = steps[2] as StageEffectStep;
    expect(window.settings.word('shape'), 'patch');
    expect(window.settings.number('kelvin'), 3200);
    expect(window.settings.number('radius'), 0.4);
    // From a role: the role is the light's source, not a side.
    final torch = steps[3] as StageEffectStep;
    expect(torch.effect.id, 'light:torch');
    expect(torch.source, const RoleTarget(RoleId('cat')));
    expect(torch.settings.word('from'), isNull);
    expect(torch.settings.word('shape'), 'beam');
    expect(torch.settings.word('beam'), 'visible');
    expect((steps[4] as StageEffectStep).effect.id, 'light:cool');
    expect((steps[4] as StageEffectStep).settings.word('from'), 'above');
    expect((steps[5] as StageEffectStep).settings.word('from'), 'left');
    expect((steps[6] as StageEffectStep).effect.id, 'light:lightning');
    for (final s in steps) {
      expect((s as StageEffectStep).settings.word(EffectSettings.more), isNull,
          reason: s.effect.id);
    }
  });

  test(
      'the windows\' light: its presets and plain words reach the step (owner, '
      '2026-12-31)', () {
    final steps = _timeline(_scene([
      _effect('light:window'),
      _effect('light:window:faint'),
      _effect('light:window:bright'),
      _effect('light:window:sunbeam'),
      _effect('light:window:moonbeam'),
      _effect('light:window:warm'),
      _effect('sunbeam through the window'),
      _effect('Sonnenstrahl durchs Fenster'),
      _effect('moonlight through the window'),
      _effect('Mondlicht durchs Fenster'),
      _effect('glowing windows'),
      _effect('helle leuchtende Fenster'),
      _effect('light:window:sunbeam tint:white'),
      _effect('sunbeam'),
      _effect('moonbeam through the window'),
      _effect('a sunbeam from the window'),
      _effect('Sonnenstrahlen durchs Fenster'),
      _effect('Mondstrahl durchs Fenster'),
      _effect('Sonnenstrahl aus dem Fenster'),
      _effect('moonlight from the window'),
    ])).cast<StageEffectStep>();
    for (final i in [14, 15, 16, 17, 18]) {
      expect(steps[i].effect.id, startsWith('light:window'), reason: '$i');
      expect(steps[i].settings.word('beam'), 'visible', reason: '$i');
    }
    expect(steps[19].effect.id, startsWith('light:window'));
    expect(steps[19].settings.word('tint'), 'silver');
    for (final s in steps.take(13)) {
      expect(s.effect.id, startsWith('light:window'), reason: s.effect.id);
      expect(s.settings.word(EffectSettings.more), isNull, reason: s.effect.id);
    }
    String? word(int i, String name) => steps[i].settings.word(name);
    expect(word(0, 'beam'), isNull);
    expect(steps[1].strength, 0.3);
    expect(steps[2].strength, 0.9);
    // A sunbeam and a moonbeam are visible shafts.
    expect((word(3, 'beam'), word(3, 'tint')), ('visible', 'golden'));
    expect((word(4, 'beam'), word(4, 'tint')), ('visible', 'silver'));
    expect(word(5, 'tint'), 'warm');
    for (final i in [6, 7]) {
      expect((word(i, 'beam'), word(i, 'tint')), ('visible', 'golden'),
          reason: '$i');
    }
    for (final i in [8, 9]) {
      expect((word(i, 'beam'), word(i, 'tint')), (null, 'silver'),
          reason: '$i');
    }
    expect(word(10, 'beam'), isNull);
    expect(steps[11].strength, 0.9);
    // A named tint wins over the preset's.
    expect((word(12, 'beam'), word(12, 'tint')), ('visible', 'white'));
    // The word alone stays sunlight.
    expect(steps[13].effect.id, 'light:sun');
  });

  test(
      'the night\'s stars: presets, settings and plain words reach the step '
      '(owner, 2026-12-30)', () {
    final steps = _timeline(_scene([
      _effect('light:star'),
      _effect('light:star:starry'),
      _effect('light:star:shining'),
      _effect('light:star stars:few shine:faint starlight:yes'),
      _effect('light:star stars many shine shining starlight no'),
      _effect('starry sky'),
      _effect('twinkling stars'),
      _effect('Sternenhimmel'),
      _effect('funkelnde Sterne'),
      _effect('a few faint stars'),
      _effect('light:star:shining starlight:no'),
      _effect('a few shining stars'),
      _effect('light:star few shining'),
      _effect('wenige leuchtende Sterne'),
    ])).cast<StageEffectStep>();
    for (final s in steps) {
      expect(s.effect.id, startsWith('light:star'));
      expect(s.settings.word(EffectSettings.more), isNull, reason: s.effect.id);
    }
    String? word(int i, String name) => steps[i].settings.word(name);
    // A bare id: the stage's defaults (some stars that twinkle, no light on the scene).
    expect(word(0, 'stars'), isNull);
    expect(word(0, 'shine'), isNull);
    // The presets.
    expect((word(1, 'stars'), word(1, 'shine')), ('many', 'twinkling'));
    expect((word(2, 'stars'), word(2, 'shine'), word(2, 'starlight')),
        ('many', 'shining', 'yes'));
    // The settings, as name:value and as the menu's words.
    expect((word(3, 'stars'), word(3, 'shine'), word(3, 'starlight')),
        ('few', 'faint', 'yes'));
    expect((word(4, 'stars'), word(4, 'shine'), word(4, 'starlight')),
        ('many', 'shining', 'no'));
    // Plain words, English and German: the alias names the stars, its own word the preset.
    expect((word(5, 'stars'), word(5, 'shine')), ('many', 'twinkling'));
    expect(word(6, 'shine'), 'twinkling');
    expect((word(7, 'stars'), word(7, 'shine')), ('many', 'twinkling'));
    expect(word(8, 'shine'), 'twinkling');
    // "few" and "many" name the number here, not a strength.
    expect((word(9, 'stars'), word(9, 'shine')), ('few', 'faint'));
    // A named setting wins over the preset's.
    expect((word(10, 'shine'), word(10, 'starlight')), ('shining', 'no'));
    // And a named number holds against a preset's, wherever it stands, in both languages.
    for (final i in [11, 12, 13]) {
      expect((
        word(i, 'stars'),
        word(i, 'shine'),
        word(i, 'starlight')
      ), (
        'few',
        'shining',
        'yes'
      ), reason: '$i');
    }
  });

  test('a beam from a source onto a role is a directed light', () {
    final step = _timeline(_scene([
      {..._effect('light:moon cold beam hard lightsource:moon'), 'who': 'cat'},
    ])).single as LightStep;
    expect(step.from, const LightSourceTarget(LookId('moon')));
    expect(step.to, const RoleTarget(RoleId('cat')));
    expect(step.colour, const LookId('cold'));
    expect(step.edge, const LookId('hard'));
    // From the sky it stays a light effect: a directed light needs a placed source.
    final sky = _timeline(_scene([
      {..._effect('light:moon beam lightsource:sky'), 'who': 'cat'},
    ])).single as StageEffectStep;
    expect(sky.source, AmbientSource.sky);
    expect(sky.settings.word('shape'), 'beam');
    expect(sky.target, const RoleId('cat'));
  });

  test('a shadow effect keeps a role off stage as its target (plan shadows)',
      () {
    final m = _scene([
      {..._effect(''), 'action': 'exit', 'who': 'cat', 'side': 'right'},
      {..._effect('shadow:looming huge'), 'who': 'cat'},
      _say('Wer ist da?'),
    ]);
    final step = _timeline(m).whereType<StageEffectStep>().single;
    expect(step.effect.category, 'shadow');
    expect(step.target, const RoleId('cat'));
    final issues = switch (validateScript(m.script)) {
      ValidScript(:final warnings) => warnings,
      InvalidScript(:final issues) => issues,
    };
    expect(
        issues.where((i) => i.kind == ScriptIssueKind.roleNotOnStage), isEmpty);
  });

  test('a passing shadow from the right goes to the left', () {
    final m = _scene([
      {..._effect('shadow:passing bird'), 'side': 'right'},
    ]);
    final step = _timeline(m).whereType<StageEffectStep>().single;
    expect(step.effect.id, 'shadow:passing');
    expect(step.direction, 180);
    final wind = _scene([
      {..._effect('weather:wind'), 'side': 'right'},
    ]);
    expect(_timeline(wind).whereType<StageEffectStep>().single.direction, 0);
  });

  test('an unknown id is kept and reported; an unread word goes to more', () {
    var m = _scene([_effect('rocket:launch')]);
    expect((_timeline(m).single as StageEffectStep).effect.id, 'rocket:launch');
    expect(m.mapped.asked, contains((AiWishKind.effect, 'rocket')));
    expect(validateScript(m.script), isA<ValidScript>());
    m = _scene([_effect('weather:sandstorm')]);
    expect((_timeline(m).single as StageEffectStep).effect.id,
        'weather:sandstorm');
    expect(m.mapped.asked, contains((AiWishKind.effect, 'sandstorm')));
    // A burst played for a nearer id is stored under the burst's id (the timing agrees).
    m = _scene([_effect('magic:twinkle')]);
    expect((_timeline(m).single as StageEffectStep).effect.id, 'magic:sparkle');
    m = _scene([_effect('weather:thunderclap')]);
    final clap = _timeline(m).single as StageEffectStep;
    expect(clap.effect.id, 'weather:thunder');
    expect(clap.isBurst, isTrue);
    m = _scene([_effect('magic:sparkle pink glittery')]);
    final sparkle = _timeline(m).single as StageEffectStep;
    expect(sparkle.settings.word(EffectSettings.more), 'glittery');
    expect(sparkle.settings.word('tint'), 'pink');
    expect(m.mapped.asked, contains((AiWishKind.effectTail, 'glittery')));
    // A text no effect reads is a wish in the stage wish.
    m = _scene([_effect('the stage shakes')]);
    expect(_timeline(m), isEmpty);
    expect(m.script.scenes.single.stageWish, 'the stage shakes');
    expect(m.mapped.asked, contains((AiWishKind.effect, null)));
  });

  test('wiggle on a role, an arc and a roll on a move', () {
    final steps = _timeline(_scene([
      {..._effect('wiggle'), 'who': 'cat'},
      {
        ..._effect('in a big arc, rolling'),
        'action': 'move',
        'who': 'cat',
        'x': 0.7,
        'y': 0.8
      },
    ]));
    expect(steps[0], isA<WiggleStep>());
    final move = steps[1] as MoveStep;
    expect(move.arc, greaterThan(0));
    expect(move.roll, isTrue);
  });

  test('a peek, an arc and a roll survive a change round', () {
    final m = _scene([
      {
        ..._effect('arc roll'),
        'action': 'move',
        'who': 'cat',
        'x': 0.7,
        'y': 0.8
      },
      {..._effect(''), 'action': 'exit', 'who': 'cat', 'side': 'left'},
      {
        ..._effect('peek'),
        'action': 'enter',
        'who': 'cat',
        'side': 'right',
        'x': 0.9,
        'y': 0.8
      },
    ]);
    final answer = scriptAsAnswer(m.script, meadowRequest());
    final again = _scene([
      for (final s in (answer['scenes']! as List).single['steps'] as List)
        {..._effect(''), ...(s as Map<String, Object?>)},
    ]);
    final steps = _timeline(again);
    final move = steps[0] as MoveStep;
    expect(move.arc, greaterThan(0));
    expect(move.roll, isTrue);
    expect((steps[2] as EnterStep).peek, isTrue);
    expect((_timeline(m)[2] as EnterStep).peek, isTrue);
  });

  test('effect steps are written back as ids with their words', () {
    final m = _scene([
      _effect('light:lamp cold flickering lightsource:lamp'),
      {..._effect('weather:rain strong'), 'seconds': 4},
      {..._effect('figure:hop'), 'who': 'cat'},
      {..._effect('weather:rain'), 'action': 'end'},
    ]);
    final answer = scriptAsAnswer(m.script, meadowRequest());
    final steps = [
      for (final s in (answer['scenes']! as List).single['steps'] as List)
        (s as Map)['text'],
    ];
    expect(steps, [
      'light:lamp lightsource:lamp tint:cold flicker:normal',
      'weather:rain strong',
      'figure:hop',
      'weather:rain',
    ]);
    // Read again, they map to the same steps.
    final again = _scene([
      for (final s in (answer['scenes']! as List).single['steps'] as List)
        {..._effect(''), ...(s as Map<String, Object?>)},
    ]);
    expect(_timeline(again).map(_described), _timeline(m).map(_described));
  });
}
