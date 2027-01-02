// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import 'sample_script.dart';

typedef K = ScriptIssueKind;
typedef P = ScenePart;

const _short = {K.tooShort};

/// One scene with the fox on stage and [timeline] after a line (format v5's looks and lights).
StoryScript lit(List<TimelineStep> timeline,
        {SceneLook? look,
        StoryLook storyLook = StoryLook.plain,
        Change opening = Change.opening,
        Change closing = Change.closing}) =>
    oneScene(timeline: [SayStep(const Narrator(), words(3)), ...timeline])
        .copyWith(
      look: storyLook,
      opening: opening,
      closing: closing,
      scenes: [
        oneScene().scenes.single.copyWith(
          look: look,
          timeline: [SayStep(const Narrator(), words(3)), ...timeline],
        ),
      ],
    );

void main() {
  group('LookId', () {
    test('is a lower camel case word with at most one dotted variant', () {
      for (final id in ['day', 'moonlitNight', 'lightning.forked', 'wash.a1']) {
        expect(LookId.isWellFormed(id), isTrue, reason: id);
      }
      for (final id in [
        '',
        'Day',
        'two words',
        'a.b.c',
        'rain-y',
        '.x',
        'x.',
        '1st',
        'a' * 41,
      ]) {
        expect(LookId.isWellFormed(id), isFalse, reason: id);
      }
      expect(const LookId('day').wellFormed, isTrue);
    });
  });

  group('Change', () {
    test('paces last 0.6, 1.1 and 1.8 s; the nearest pace of a length', () {
      expect([for (final p in ChangePace.values) p.duration.inMilliseconds],
          [600, 1100, 1800]);
      expect(ChangePace.nearest(const Duration(milliseconds: 1000)),
          ChangePace.normal);
      expect(ChangePace.nearest(const Duration(milliseconds: 1500)),
          ChangePace.slow);
      expect(ChangePace.nearest(Duration.zero), ChangePace.quick);
      expect(const Change(pace: ChangePace.slow).duration,
          const Duration(milliseconds: 1800));
    });

    test(
        'the defaults: a paper dissolve opens, a slow fade closes, a night '
        'fade between', () {
      expect(Change.opening.kind, ChangeKind.paperDissolve);
      expect(Change.closing.pace, ChangePace.slow);
      expect(Change.between, const Change());
      expect((Change.between.kind, Change.between.colour, Change.between.edge),
          (ChangeKind.fade, ChangeColour.night, ChangeEdge.soft));
    });

    test('compares by value', () {
      expect(const Change(kind: ChangeKind.iris, at: StagePoint(0.2, 0.3)),
          const Change(kind: ChangeKind.iris, at: StagePoint(0.2, 0.3)));
      expect(const Change(kind: ChangeKind.iris),
          isNot(const Change(kind: ChangeKind.paperWipe)));
      expect(const Change().hashCode, const Change().hashCode);
      expect(const Cut(), const Cut());
      expect(const Pan(toward: StageDirection.up),
          isNot(const Pan(toward: StageDirection.down)));
    });
  });

  group('looks', () {
    test('a plain scene look: a clear sky by day, nothing else', () {
      // The default is a clear day at noon (plan light-rig, Decision 11).
      expect(SceneLook.plain.weather, LookIds.clear);
      expect(SceneLook.plain.time, LookIds.day);
      expect(SceneLook.plain.nightStrength, TimeStrength.normal);
      expect(SceneLook.plain.lightSources, LightSources.auto);
      expect(SceneLook.plain.skyBodies, SkyBodies.auto);
      expect(SceneLook.plain.variants, isEmpty);
      expect((SceneLook.plain.mood, SceneLook.plain.season), (null, null));
      expect(StoryLook.plain, const StoryLook());
    });

    test('a scene look copies and compares by value', () {
      final look = SceneLook(
          weather: LookIds.rainy,
          variants: const {'lightning': LookId('lightning.forked')});
      expect(
          look,
          SceneLook(
              weather: LookIds.rainy,
              variants: const {'lightning': LookId('lightning.forked')}));
      final night = look.copyWith(time: LookIds.night);
      expect(night.time, LookIds.night);
      expect(night.variants, look.variants);
      expect(night, isNot(look));
    });

    test('a look step changes something; its pace is its length', () {
      expect(const LookStep().changesSomething, isFalse);
      expect(const LookStep(weather: LookIds.snowy).changesSomething, isTrue);
      expect(const LookStep(weather: LookIds.snowy),
          const LookStep(weather: LookIds.snowy));
    });

    test(
        'a form says whether a material is a burst, whichever word comes first',
        () {
      for (final id in ['sparks:lasting', 'dust:lasting', 'sparks:trail']) {
        expect(StageEffectStep.isBurstEffect(EffectId(id)), isFalse,
            reason: id);
      }
      for (final id in [
        'sparks', 'dust', 'burst:sparks', 'fire:burst', 'hearts:burst',
        'water:impact', 'leaves:once', //
      ]) {
        expect(StageEffectStep.isBurstEffect(EffectId(id)), isTrue, reason: id);
      }
      expect(StageEffectStep(const EffectId('fire:burst')).stepDuration,
          TimingDefaults.fireBurst);
    });

    test('thunder is one-shot and lasts its flashes; a rainbow lasts', () {
      expect(StageEffectStep.isBurstEffect(EffectIds.weatherThunder), isTrue);
      expect(StageEffectStep.isBurstEffect(EffectIds.weatherRainbow), isFalse);
      expect(StageEffectStep(EffectIds.weatherThunder).stepDuration,
          TimingDefaults.thunder);
    });
  });

  group('copies keep format v5\'s parts', () {
    test('a script and a scene keep their looks, opening and closing', () {
      final script = lit(const [],
          look: SceneLook(weather: LookIds.snowy),
          storyLook: const StoryLook(mood: LookIds.calm),
          opening: const Change(kind: ChangeKind.iris),
          closing: const Change(colour: ChangeColour.black));
      final copy = script.copyWith(cast: const [foxMember]);
      expect(copy.look, script.look);
      expect(copy.opening, script.opening);
      expect(copy.closing, script.closing);
      final scene = copy.scenes.single.copyWith(timeline: const []);
      expect(scene.look.weather, LookIds.snowy);
    });

    test('a story keeps its audience; the default is child', () {
      final story = Story(
        id: const StoryId('s'),
        title: 't',
        language: 'en',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
        content: ScriptedStory(lit(const [])),
      );
      expect(story.audience, StoryAudience.child);
      final teen = story.copyWith(audience: StoryAudience.teen);
      expect(teen.copyWith(title: 'u').audience, StoryAudience.teen);
    });

    test('the audience is an open word: known ones and well-formed others', () {
      expect(StoryAudience.known, [
        StoryAudience.little,
        StoryAudience.child,
        StoryAudience.teen,
        StoryAudience.adult
      ]);
      expect([for (final a in StoryAudience.known) a.id],
          ['little', 'child', 'teen', 'adult']);
      expect(StoryAudience.isWellFormed('little'), isTrue);
      expect(StoryAudience.isWellFormed('grown-ups'), isTrue);
      expect(const StoryAudience('grown-ups').isKnown, isFalse);
      for (final id in ['', 'Kids', 'a b', '-x', 'a' * 33]) {
        expect(StoryAudience.isWellFormed(id), isFalse, reason: id);
      }
    });

    test('a story uses the figures its lights and particles name', () {
      final story = Story(
        id: const StoryId('s'),
        title: 't',
        language: 'en',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
        content: ScriptedStory(lit([
          const LightStep(FigureTarget(FigureRef('f-sun')), RoleTarget(fox)),
          ParticlesStep(ParticlesKind.custom,
              spec: ParticleSpec(
                  shape: ParticleShape.sprite,
                  sprite: const FigureRef('f-leaf'),
                  source: ParticleSource.edgeTop)),
        ])),
      );
      expect(story.figures,
          containsAll(const [FigureRef('f-sun'), FigureRef('f-leaf')]));
    });
  });

  group('validation', () {
    test('a plain script with its default changes is valid', () {
      expect(issuesOf(lit(const []), except: _short), isEmpty);
    });

    test('a cross-fade can\'t open or close a show; an iris must be on stage',
        () {
      expect(
          issuesOf(
              lit(const [],
                  opening: const Change(kind: ChangeKind.crossFade),
                  closing: const Change(
                      kind: ChangeKind.iris, at: StagePoint(1.5, 0.5))),
              except: _short),
          [
            issue(K.crossFadeNotBetween, part: P.transition, index: 0),
            issue(K.positionOutOfRange, part: P.transition, index: 1),
          ]);
    });

    test('malformed look ids are rejected wherever they are', () {
      expect(
          issuesOf(
              lit(
                [
                  const LookStep(weather: LookId('Stormy')),
                  const GlowStep(RoleTarget(fox), colour: LookId('a b')),
                  const LightStep(
                      LightSourceTarget(LookId('x.y.z')), RoleTarget(fox)),
                ],
                look: SceneLook(variants: const {'Bad': LookId('ok')}),
                storyLook: const StoryLook(season: LookId('')),
              ),
              except: _short),
          [
            issue(K.malformedLookId, part: P.look),
            issue(K.malformedLookId, scene: 0, part: P.look),
            issue(K.malformedLookId, scene: 0, part: P.timeline, index: 1),
            issue(K.malformedLookId, scene: 0, part: P.timeline, index: 2),
            issue(K.malformedLookId, scene: 0, part: P.timeline, index: 3),
          ]);
    });

    test('a light on a role not in the cast is rejected; off stage it warns',
        () {
      expect(
          issuesOf(
              lit(const [
                FocusStep(RoleTarget(ghost)),
                GlowStep(RoleTarget(hedgehog)),
                LightingEnd(target: RoleTarget(hedgehog)),
              ], look: SceneLook(lightOn: ghost)),
              except: _short),
          [
            issue(K.unknownRole, scene: 0, part: P.look, role: ghost),
            issue(K.unknownRole,
                scene: 0, part: P.timeline, index: 1, role: ghost),
            issue(K.lightTargetNotOnStage,
                scene: 0, part: P.timeline, index: 2, role: hedgehog),
          ]);
      // Only a warning (as tooShort): the script stays playable.
      expect(validateScript(lit(const [GlowStep(RoleTarget(hedgehog))])),
          isA<ValidScript>());
    });

    test('at most 24 lighting steps and 2 toolkit uses a scene, 12 variants',
        () {
      final many = lit([
        for (var i = 0; i < ScriptLimits.maxLightingSteps + 1; i++)
          const GlowStep(RoleTarget(fox)),
      ]);
      expect(issuesOf(many, except: _short),
          [issue(K.tooManyLightingSteps, scene: 0)]);
      final toolkit = lit([
        for (var i = 0; i < ScriptLimits.maxToolkitUses + 1; i++)
          WashStep(WashSpec()),
      ]);
      expect(issuesOf(toolkit, except: _short),
          [issue(K.tooManyLightingSteps, scene: 0)]);
      final variants = lit(const [],
          look: SceneLook(variants: {
            for (var i = 0; i <= ScriptLimits.maxSceneVariants; i++)
              'r$i': const LookId('v'),
          }));
      expect(issuesOf(variants, except: _short),
          [issue(K.tooManyLightingSteps, scene: 0, part: P.look)]);
    });

    test('the toolkit\'s ranges: wash strength by blend, particle budget', () {
      List<Issue> of(TimelineStep step) =>
          issuesOf(lit([step]), except: _short);
      final out = [
        issue(K.parameterOutOfRange, scene: 0, part: P.timeline, index: 1)
      ];
      expect(of(WashStep(WashSpec(blend: WashBlend.shade), strength: 0.45)),
          isEmpty);
      expect(
          of(WashStep(WashSpec(blend: WashBlend.shade), strength: 0.5)), out);
      expect(of(WashStep(WashSpec(colours: const [0xFF000000]))), out);
      expect(of(WashStep(WashSpec(region: WashRegion.target))), out);
      // 20 a second for 2.5 s: 50 alive.
      expect(
          of(ParticlesStep(ParticlesKind.custom,
              spec: ParticleSpec(source: ParticleSource.edgeTop))),
          isEmpty);
      // 60 a second for 10 s: 600 alive, over the budget of 150.
      expect(
          of(ParticlesStep(ParticlesKind.custom,
              spec: ParticleSpec(
                  source: ParticleSource.edgeTop, rate: 60, lifetime: 10))),
          out);
      // Custom particles from the step's target need one; a preset brings its own source.
      expect(
          of(ParticlesStep(ParticlesKind.custom, spec: ParticleSpec())), out);
      expect(
          of(ParticlesStep(ParticlesKind.custom,
              from: const RoleTarget(fox), spec: ParticleSpec())),
          isEmpty);
      expect(
          of(ParticlesStep(ParticlesKind.custom,
              spec: ParticleSpec(preset: const LookId('particles.hearts')))),
          isEmpty);
      expect(
          of(ParticlesStep(ParticlesKind.custom,
              spec: ParticleSpec(shape: ParticleShape.sprite))),
          out);
      expect(of(const ParticlesStep(ParticlesKind.custom)), out);
      expect(
          of(const ParticlesStep(ParticlesKind.magic, from: RoleTarget(fox))),
          out,
          reason: 'magic flies to a target');
      expect(
          of(const ParticlesStep(ParticlesKind.impact,
              from: RoleTarget(fox), strength: LookStrength.off)),
          out);
      expect(of(const FocusStep(RoleTarget(fox), strength: LookStrength.off)),
          out);
      expect(of(const LookStep()), out);
      expect(of(const StageEffectEnd(effect: EffectIds.weatherThunder)), out);
    });

    test('the particles budget counts a burst once', () {
      expect(ParticleSpec(rate: 60, burst: true).alive, 60);
      expect(ParticleSpec(rate: 10, reach: 400, speed: 100).life, 4);
      expect(ParticleSpec(rate: 10, lifetime: 2).alive, 20);
    });
  });
}
