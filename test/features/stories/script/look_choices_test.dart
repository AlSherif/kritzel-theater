// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

/// The look-id rule (plan writer-looks, Decision 4; review G3): every look id of a script must
/// be in its axis of the vocabulary, a variant also of its stage effect kind; an axis without
/// entries isn't checked.
LookEntry _e(String id, LookAxis axis, {String? kind}) =>
    LookEntry(LookId(id), axis, const {'de': 'x', 'en': 'x'}, 'hint',
        effectKind: kind);

final _choices = LookChoices({
  LookAxis.weather: [
    _e('neutral', LookAxis.weather),
    _e('clear', LookAxis.weather),
    _e('sunny', LookAxis.weather)
  ],
  LookAxis.time: [_e('day', LookAxis.time), _e('night', LookAxis.time)],
  LookAxis.season: [_e('none', LookAxis.season), _e('winter', LookAxis.season)],
  LookAxis.mood: [_e('none', LookAxis.mood), _e('calm', LookAxis.mood)],
  LookAxis.variant: [
    _e('lightning.forked', LookAxis.variant, kind: 'thunder'),
    _e('rain.downpour', LookAxis.variant, kind: 'rain'),
    _e('glow.warm', LookAxis.variant, kind: 'glow'),
    _e('glow.changing', LookAxis.variant, kind: 'glow'),
  ],
  LookAxis.wash: [_e('wash.sunsetSky', LookAxis.wash)],
  LookAxis.particles: [_e('particles.hearts', LookAxis.particles)],
});

const _hero = RoleId('hero');

StoryScript _script(
        {StoryLook look = StoryLook.plain,
        SceneLook? sceneLook,
        List<TimelineStep> timeline = const [SayStep(Narrator(), 'Hi')]}) =>
    StoryScript(
      cast: const [CastMember(id: _hero, name: 'Hero', figure: FigureRef('f'))],
      look: look,
      scenes: [
        Scene(id: 's1', timeline: const [SayStep(Narrator(), 'Hi')]),
        Scene(
          id: 's2',
          look: sceneLook,
          onStage: const [Placement(role: _hero, at: StagePoint(0.5, 0.9))],
          timeline: timeline,
        ),
      ],
    );

void main() {
  test('a script of known ids has none', () {
    final script = _script(
      look: const StoryLook(mood: LookId('calm'), season: LookId('winter')),
      sceneLook: SceneLook(
          weather: const LookId('sunny'),
          time: const LookId('night'),
          variants: const {'lightning': LookId('lightning.forked')}),
      timeline: [
        const LookStep(weather: LookId('neutral'), time: LookId('day')),
        StageEffectStep(EffectIds.weatherThunder,
            variant: LookId('lightning.forked')),
        const GlowStep(RoleTarget(_hero), colour: LookId('changing')),
        const LightStep(LightSourceTarget(LookId('moon')), RoleTarget(_hero),
            colour: LookId('warm')),
        ParticlesStep(ParticlesKind.custom,
            from: const RoleTarget(_hero),
            spec: ParticleSpec(preset: const LookId('particles.hearts'))),
        WashStep(WashSpec(preset: const LookId('wash.sunsetSky'))),
      ],
    );
    expect(unknownLookIds(script, _choices), isEmpty);
  });

  test('every axis reports its unknown ids with where they stand', () {
    final script = _script(
      look: const StoryLook(mood: LookId('grumpy'), season: LookId('monsoon')),
      sceneLook: SceneLook(
          weather: const LookId('sunnyish'),
          time: const LookId('noon'),
          mood: const LookId('sleepy'),
          season: const LookId('summer')),
      timeline: [
        const LookStep(weather: LookId('hail')),
        WashStep(WashSpec(preset: const LookId('wash.rainbowSky'))),
        TogetherStep([
          ParticlesStep(ParticlesKind.custom,
              from: const RoleTarget(_hero),
              spec: ParticleSpec(preset: const LookId('particles.stars'))),
          const SayStep(Narrator(), 'Oh'),
        ]),
      ],
    );
    final unknown = unknownLookIds(script, _choices);
    expect([
      for (final u in unknown) '${u.scene}|${u.where}|${u.what}|${u.id}'
    ], [
      'null|story mood look|mood|grumpy',
      'null|story season|season|monsoon',
      '1|look weather|weather|sunnyish',
      '1|look time|time|noon',
      '1|look mood|mood|sleepy',
      '1|look season|season|summer',
      '1|step 1 weather|weather|hail',
      '1|step 2 wash preset|wash|wash.rainbowSky',
      '1|step 3 part 1 particles preset|particles|particles.stars',
    ]);
  });

  test('a variant must be one of its effect kind or renderer', () {
    final script = _script(
      sceneLook: SceneLook(variants: const {
        'lightning': LookId('rain.downpour'),
        'rain': LookId('rain.downpour'),
      }),
      timeline: const [
        StageEffectStep(EffectIds.weatherRain,
            variant: LookId('lightning.forked')),
        StageEffectStep(EffectIds.weatherRain,
            variant: LookId('rain.downpour')),
        // A storm names no renderer: a known variant fits (its thunder takes it).
        StageEffectStep(EffectId('weather:storm'),
            variant: LookId('lightning.forked')),
        GlowStep(RoleTarget(_hero), colour: LookId('teal')),
        LightStep(PointTarget(StagePoint(0.1, 0.1)), RoleTarget(_hero),
            colour: LookId('glow.warm')),
      ],
    );
    final unknown = unknownLookIds(script, _choices);
    expect([
      for (final u in unknown) '${u.where}|${u.what}|${u.id}'
    ], [
      'look variant of lightning|variant|rain.downpour',
      'step 1 variant of weather:rain|variant|lightning.forked',
      'step 4 glow colour|colour|teal',
      'step 5 light colour|colour|glow.warm',
    ]);
  });

  test('an axis the vocabulary has no entries for is not checked', () {
    final script = _script(
        sceneLook: SceneLook(weather: const LookId('anything')),
        timeline: const [GlowStep(RoleTarget(_hero), colour: LookId('teal'))]);
    expect(unknownLookIds(script, LookChoices.none), isEmpty);
    final weathers = LookChoices({
      LookAxis.weather: [
        _e('neutral', LookAxis.weather),
        _e('clear', LookAxis.weather),
        _e('sunny', LookAxis.weather)
      ],
    });
    expect([for (final u in unknownLookIds(script, weathers)) '${u.id}'],
        ['anything']);
  });
}
