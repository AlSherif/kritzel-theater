// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

const _fixtures = 'test/fixtures/stories';

/// Good fixtures of the current version (6): valid storage documents in the encoder's canonical
/// form. The first seven are the version 5 fixtures as the migration writes them;
/// `every_feature_v6` is [everyTypeStory] (every field of format v6, an unknown audience).
const goodFixtures = [
  ...v5GoodFixtures,
  'every_feature_v6.json',
];

/// Good fixtures of version 5: each migrates to the version 6 fixture of the same name. The
/// first six are the version 4 fixtures as that migration wrote them; `every_feature_v5` was
/// [everyTypeStory] in version 5 (every field of format v5).
const v5GoodFixtures = [
  ...v4GoodFixtures,
  'every_feature_v5.json',
];

/// Good fixtures of version 4: each migrates to the version 5 fixture of the same name. The
/// first five are the version 3 fixtures as that migration wrote them (only the version
/// changed); `unknown_parts` holds what version 4 didn't know at every level (ADR-0026: an
/// unknown mark, mood, step and keys).
const v4GoodFixtures = [
  ...v3GoodFixtures,
  'unknown_parts.json',
];

/// Good fixtures of version 3: each migrates to the version 4 and 5 fixtures of the same name.
const v3GoodFixtures = [
  'minimal.json',
  'full.json',
  'invalid_script.json',
  'every_feature.json',
  'every_feature_v3.json',
];

/// A document of a newer version (7) whose known parts read: unknown keys, a mark, a style, an
/// unknown step, a known step that doesn't read here, an unknown change kind and audience
/// (ADR-0026, rule 2).
const newerFixture = 'newer_version.json';

/// Version 5 documents an app of format v4 must open (Decision 11 of plan script-format-v5):
/// every v5 step, look and change, read with the v4 rules (`v4_reader.dart`).
const newerForV4Fixtures = ['every_lighting.json'];

/// Good fixtures of version 2: each migrates to the version 3 and 4 fixtures of the same name. Its
/// `every_feature` is [everyTypeStory] as it was in version 2.
const v2GoodFixtures = [
  'minimal.json',
  'full.json',
  'invalid_script.json',
  'every_feature.json',
];

/// Good fixtures of version 1: each migrates (through version 2) to the version 3 fixture of the
/// same name; its version 2 fixture is the first step.
const v1GoodFixtures = ['minimal.json', 'full.json', 'invalid_script.json'];

const _scene0 = r'$.story.content.script.scenes[0]';

/// The bad fixtures every version shares, one defect each, with the problem and path
/// [decodeStory] must report.
const _sharedBad = <String, (StoryFormatProblem, String)>{
  'not_an_object.json': (StoryFormatProblem.notAStory, r'$'),
  'wrong_format.json': (StoryFormatProblem.notAStory, r'$.format'),
  'missing_version.json': (StoryFormatProblem.invalid, r'$.version'),
  'unknown_content_type.json': (
    StoryFormatProblem.invalid,
    r'$.story.content.type'
  ),
  'missing_key.json': (
    StoryFormatProblem.invalid,
    '$_scene0.timeline[0].durationMs'
  ),
  'wrong_type.json': (
    StoryFormatProblem.invalid,
    '$_scene0.timeline[0].durationMs'
  ),
  'fractional_count.json': (
    StoryFormatProblem.invalid,
    '$_scene0.timeline[0].times'
  ),
  'bad_color.json': (
    StoryFormatProblem.invalid,
    '$_scene0.backdrop.fill.color'
  ),
  'local_date.json': (StoryFormatProblem.invalid, r'$.story.createdAt'),
  'bad_enum.json': (StoryFormatProblem.invalid, '$_scene0.onStage[0].facing'),
  'null_list.json': (StoryFormatProblem.invalid, '$_scene0.timeline'),
};

/// What versions 1 to 3 reject and version 4 keeps (ADR-0026).
const _strictBad = <String, (StoryFormatProblem, String)>{
  'unknown_step_type.json': (
    StoryFormatProblem.invalid,
    '$_scene0.timeline[0].type'
  ),
  'unknown_key.json': (StoryFormatProblem.invalid, '$_scene0.onStage[0].size'),
};

/// The bad fixtures versions 2 to 4 share.
const _sinceV2Bad = <String, (StoryFormatProblem, String)>{
  'unknown_direction.json': (
    StoryFormatProblem.invalid,
    '$_scene0.transition.toward'
  ),
  'unknown_effect_kind.json': (
    StoryFormatProblem.invalid,
    '$_scene0.timeline[0].kind'
  ),
  'missing_travellers.json': (
    StoryFormatProblem.invalid,
    '$_scene0.travel.travellers'
  ),
  'bad_origin.json': (StoryFormatProblem.invalid, r'$.story.origin'),
  'bad_placement_scale.json': (
    StoryFormatProblem.invalid,
    '$_scene0.onStage[0].scale'
  ),
};

/// The bad fixtures versions 3 and 4 share.
const _sinceV3Bad = <String, (StoryFormatProblem, String)>{
  'duplicate_mark.json': (StoryFormatProblem.invalid, r'$.story.marks[1]'),
  'bad_based_on.json': (StoryFormatProblem.invalid, r'$.story.basedOn'),
  'bad_brief.json': (StoryFormatProblem.invalid, r'$.story.brief.ownLines'),
  'unknown_enter_direction.json': (
    StoryFormatProblem.invalid,
    '$_scene0.timeline[0].from'
  ),
  'missing_enter_scale.json': (
    StoryFormatProblem.invalid,
    '$_scene0.timeline[0].scale'
  ),
};

/// The bad fixtures versions 4 and 5 share.
const _sinceV4Bad = <String, (StoryFormatProblem, String)>{
  'bad_mark.json': (StoryFormatProblem.invalid, r'$.story.marks[0]'),
  'too_many_marks.json': (StoryFormatProblem.invalid, r'$.story.marks'),
  // A newer document whose known parts don't read (ADR-0026, rule 2).
  'newer_broken.json': (StoryFormatProblem.newerVersion, r'$.story.title'),
};

/// The bad fixtures versions 5 and 6 share (one per rule of version 5).
const _sinceV5Bad = <String, (StoryFormatProblem, String)>{
  'bad_audience.json': (StoryFormatProblem.invalid, r'$.story.audience'),
  'missing_audience.json': (StoryFormatProblem.invalid, r'$.story.audience'),
  'curtain_in_v5.json': (
    StoryFormatProblem.invalid,
    '$_scene0.transition.type'
  ),
  'fade_without_change.json': (
    StoryFormatProblem.invalid,
    '$_scene0.transition.change'
  ),
  'missing_scene_look.json': (StoryFormatProblem.invalid, '$_scene0.look'),
  'missing_opening.json': (
    StoryFormatProblem.invalid,
    r'$.story.content.script.opening'
  ),
  'unknown_look_pace.json': (
    StoryFormatProblem.invalid,
    '$_scene0.timeline[0].pace'
  ),
  'unknown_target.json': (
    StoryFormatProblem.invalid,
    '$_scene0.timeline[0].target.type'
  ),
  'unknown_wash_blend.json': (
    StoryFormatProblem.invalid,
    '$_scene0.timeline[0].spec.blend'
  ),
  'bad_variants.json': (StoryFormatProblem.invalid, '$_scene0.look.variants'),
};

/// Bad fixtures of the current version (6): the version 5 ones in version 6 form (without the
/// unknown effect kind: version 6's effects are open ids), and one per rule of version 6.
final badFixtures = <String, (StoryFormatProblem, String)>{
  ..._sharedBad,
  ..._sinceV2Bad,
  ..._sinceV3Bad,
  ..._sinceV4Bad,
  ..._sinceV5Bad,
  'malformed_effect_id.json': (
    StoryFormatProblem.invalid,
    '$_scene0.timeline[0].effect'
  ),
  'six_segment_effect_id.json': (
    StoryFormatProblem.invalid,
    '$_scene0.timeline[0].effect'
  ),
  'too_many_settings.json': (
    StoryFormatProblem.invalid,
    '$_scene0.timeline[0].settings'
  ),
  'non_finite_setting.json': (
    StoryFormatProblem.invalid,
    '$_scene0.timeline[0].settings.size'
  ),
  'bad_end_category.json': (
    StoryFormatProblem.invalid,
    '$_scene0.timeline[0].category'
  ),
  'missing_settings.json': (
    StoryFormatProblem.invalid,
    '$_scene0.timeline[0].settings'
  ),
}..remove('unknown_effect_kind.json');

/// Bad fixtures of version 5, read through the migration. Its `newer_broken.json` (a version 5
/// story claiming version 6) is now a broken version 6 document; its `unknown_effect_kind.json`
/// is rejected by the migration at its kind, as the version 5 reader rejected it.
final v5BadFixtures = <String, (StoryFormatProblem, String)>{
  ..._sharedBad,
  ..._sinceV2Bad,
  ..._sinceV3Bad,
  ..._sinceV4Bad,
  ..._sinceV5Bad,
  'newer_broken.json': (StoryFormatProblem.invalid, r'$.story.title'),
};

/// Bad fixtures of version 4, read through the migration. Its `newer_version.json` (a version 4
/// story claiming version 5) is now a broken version 5 document; its `unknown_effect_kind.json`
/// (thunder) opens now: version 5 knows thunder.
final v4BadFixtures = <String, (StoryFormatProblem, String)>{
  ..._sharedBad,
  ..._sinceV2Bad,
  ..._sinceV3Bad,
  'bad_mark.json': (StoryFormatProblem.invalid, r'$.story.marks[0]'),
  'too_many_marks.json': (StoryFormatProblem.invalid, r'$.story.marks'),
}..remove('unknown_effect_kind.json');

/// Bad fixtures of version 3. Its `newer_version.json` (a version 3 story claiming version 4)
/// is now a good version 4 document (tested apart).
const v3BadFixtures = <String, (StoryFormatProblem, String)>{
  ..._sharedBad,
  ..._strictBad,
  ..._sinceV2Bad,
  ..._sinceV3Bad,
  'unknown_mark.json': (StoryFormatProblem.invalid, r'$.story.marks[0]'),
  // What only version 5 knows, rejected at its path as the version 3 decoder rejected it.
  'v5_story_key_in_v3.json': (StoryFormatProblem.invalid, r'$.story.audience'),
  'v5_scene_key_in_v3.json': (StoryFormatProblem.invalid, '$_scene0.look'),
  'v5_step_in_v3.json': (
    StoryFormatProblem.invalid,
    '$_scene0.timeline[0].type'
  ),
  'v5_effect_kind_in_v3.json': (
    StoryFormatProblem.invalid,
    '$_scene0.timeline[0].kind'
  ),
};

/// Bad fixtures of version 2, read through the migration. Its `newer_version.json` (a version 2
/// story claiming version 3) is now a broken version 3 document; the `v3_*` ones hold what only
/// version 3 knows.
const v2BadFixtures = <String, (StoryFormatProblem, String)>{
  ..._sharedBad,
  ..._strictBad,
  ..._sinceV2Bad,
  'newer_version.json': (StoryFormatProblem.invalid, r'$.story.marks'),
  'v3_key_in_v2.json': (
    StoryFormatProblem.invalid,
    '$_scene0.timeline[0].scale'
  ),
  'v3_direction_in_v2.json': (
    StoryFormatProblem.invalid,
    '$_scene0.timeline[0].from'
  ),
  'v3_story_key_in_v2.json': (StoryFormatProblem.invalid, r'$.story.brief'),
};

/// Bad fixtures of version 1, read through the migration. Its `newer_version.json` (a version 1
/// story claiming version 2) is now a broken version 2 document; the `v2_*` ones hold what only
/// version 2 knows.
const v1BadFixtures = <String, (StoryFormatProblem, String)>{
  ..._sharedBad,
  ..._strictBad,
  'newer_version.json': (StoryFormatProblem.invalid, r'$.story.sources'),
  'v2_key_in_v1.json': (
    StoryFormatProblem.invalid,
    '$_scene0.onStage[0].scale'
  ),
  'v2_direction_in_v1.json': (
    StoryFormatProblem.invalid,
    '$_scene0.transition.toward'
  ),
  'v2_step_in_v1.json': (
    StoryFormatProblem.invalid,
    '$_scene0.timeline[0].type'
  ),
  'v2_backdrop_in_v1.json': (
    StoryFormatProblem.invalid,
    '$_scene0.backdrop.type'
  ),
};

/// The parsed JSON of a good fixture of [version].
Object? good(String name, {int version = 6}) =>
    _read('$_fixtures/v$version/good/$name');

/// The parsed JSON of a bad fixture of [version].
Object? bad(String name, {int version = 6}) =>
    _read('$_fixtures/v$version/bad/$name');

/// The parsed JSON of a version 5 fixture a version 4 app must open.
Object? newerForV4(String name) => _read('$_fixtures/v5/newer_for_v4/$name');

Object? _read(String path) => jsonDecode(File(path).readAsStringSync());

/// A story built in Dart that uses every type and variant of the model, with non-default values
/// wherever the model has defaults.
Story everyTypeStory() => Story(
      id: const StoryId('s-every'),
      title: 'Every type',
      language: 'en',
      createdAt: DateTime.utc(2026, 12, 8, 9, 30, 15, 123, 456),
      updatedAt: DateTime.utc(2026, 12, 8, 10),
      tags: const ['a', 'b'],
      // Given unsorted: the story keeps them by name.
      marks: const [SystemMark.sample, SystemMark.draft],
      sources: const [DrawingRef('d-1'), DrawingRef('d-2')],
      origin: ResourceOrigin.imported,
      basedOn: const StoryId('s-first'),
      // A well-formed audience this version doesn't know: kept and stored.
      audience: const StoryAudience('family'),
      brief: StoryBrief(
        prompt: 'A cat and a dog find a rainbow.',
        ownLines: const ['Cat: Meow.', 'Narrator: The end.'],
        tone: 'funny',
        genre: 'fairyTale',
        seed: 'aNewFriend',
        stageSets: const [StageSetId('set-1')],
        figures: const [FigureRef('f-cat'), FigureRef('f-dog')],
      ),
      content: ScriptedStory(
        StoryScript(
          mood: StoryMood.spookyButKind,
          style: StoryStyle.crayon,
          look:
              const StoryLook(mood: LookId('dreamy'), season: LookId('winter')),
          opening: const Change(
              kind: ChangeKind.paperWipe,
              pace: ChangePace.quick,
              colour: ChangeColour.black,
              edge: ChangeEdge.dreamy,
              toward: StageDirection.left),
          closing: const Change(
              kind: ChangeKind.iris,
              pace: ChangePace.slow,
              colour: ChangeColour.sunset,
              edge: ChangeEdge.crisp,
              at: StagePoint(0.25, 0.5)),
          cast: const [
            CastMember(
              id: RoleId('cat'),
              name: 'Cat',
              figure: FigureRef('f-cat'),
              voice: Voice(pitch: 1.25, speed: 0.75),
            ),
            CastMember(
                id: RoleId('dog'), name: 'Dog', figure: FigureRef('f-dog')),
          ],
          scenes: [
            Scene(
              id: 'one',
              transition: const Cut(),
              look: SceneLook(
                weather: const LookId('snowy'),
                time: const LookId('moonlitNight'),
                nightStrength: TimeStrength.strong,
                lightOn: const RoleId('cat'),
                lightSources: LightSources.off,
                skyBodies: SkyBodies.asDrawn,
                variants: const {'lightning': LookId('lightning.forked')},
                mood: const LookId('calm'),
                season: const LookId('autumn'),
              ),
              backdrop: const ImageBackdrop(DrawingRef('d-1')),
              stageWish: 'A rainbow over the hill',
              onStage: const [
                Placement(
                    role: RoleId('cat'),
                    at: StagePoint(0.25, 0.75),
                    facing: Facing.left,
                    scale: 2.5,
                    figure: FigureRef('f-kitten')),
              ],
              timeline: [
                const SayStep(Narrator(), 'Once.'),
                const SayStep(RoleSpeaker(RoleId('cat')), 'Meow.',
                    recording: ClipRef('m-1')),
                const EnterStep(RoleId('dog'), StagePoint(0.1, 0.8),
                    from: StageDirection.left, peek: true),
                const EnterStep(RoleId('dog'), StagePoint(0.5, 1),
                    from: StageDirection.up,
                    scale: 0.5,
                    duration: Duration(milliseconds: 1200)),
                const ExitStep(RoleId('dog'),
                    toward: StageDirection.down,
                    duration: Duration(milliseconds: 900)),
                const MoveStep(RoleId('cat'), StagePoint(0, 0.5),
                    duration: Duration(milliseconds: 700)),
                const MoveStep(RoleId('cat'), StagePoint(0.5, 0.75),
                    arc: 0.25, roll: true),
                const WaitStep(Duration(milliseconds: 250)),
                TogetherStep(const [
                  BounceStep(RoleId('cat'),
                      times: 4, duration: Duration(milliseconds: 1100)),
                  WiggleStep(RoleId('dog'),
                      duration: Duration(milliseconds: 800)),
                ]),
                const SpinStep(RoleId('cat'),
                    turns: 2, duration: Duration(milliseconds: 1300)),
                const FlipStep(RoleId('cat'),
                    duration: Duration(milliseconds: 200)),
                const ScaleStep(RoleId('cat'), 0.75,
                    duration: Duration(milliseconds: 600)),
                FigureEffectStep(RoleId('cat'), EffectIds.figureFallOver,
                    strength: 0.9,
                    direction: StageSide.left,
                    duration: Duration(milliseconds: 1000)),
                FigureEffectStep(RoleId('cat'), EffectIds.figureRest),
                const TransformStep(RoleId('cat'), FigureRef('f-tiger'),
                    look: TransformLook.spin,
                    duration: Duration(milliseconds: 1500)),
                StageEffectStep(EffectIds.magicSparkle,
                    target: RoleId('cat'),
                    strength: 0.3,
                    colour: 0xFFFFC94D,
                    at: StagePoint(0.5, 0.25),
                    direction: 82.5,
                    duration: Duration(milliseconds: 2000)),
                StageEffectStep(EffectIds.weatherRain),
                const StageEffectEnd(effect: EffectIds.weatherRain),
                const StageEffectEnd(),
                StageEffectStep(EffectIds.weatherThunder,
                    strength: 0.9, variant: LookId('lightning.forked')),
                StageEffectStep(EffectIds.weatherRainbow),
                const StageEffectEnd(effect: EffectIds.weatherRainbow),
                ...everyEffectV6Step(),
                ...everyLightingStep(),
              ],
            ),
            Scene(
              id: 'two',
              transition: const Change(
                  kind: ChangeKind.crossFade,
                  pace: ChangePace.slow,
                  colour: ChangeColour.paper),
              backdrop: CanvasBackdrop(
                fill: const GradientFill(
                    topArgb: 0x80abcdef, bottomArgb: 0x00000001),
                items: const [
                  BackdropItem(
                      figure: FigureRef('f-tree'),
                      at: StagePoint(0.1, 0.9),
                      scale: 2,
                      facing: Facing.asDrawn),
                ],
              ),
              timeline: const [WaitStep(Duration(seconds: 1))],
            ),
            Scene(
              id: 'three',
              transition: const Change(
                  kind: ChangeKind.iris,
                  colour: ChangeColour.black,
                  edge: ChangeEdge.crisp,
                  at: StagePoint(0.8, 0.8)),
              backdrop: const ScreenBackdrop(ScreenRef('set-1/screen-2')),
              onStage: const [
                Placement(role: RoleId('cat'), at: StagePoint(0.5, 0.8)),
                Placement(role: RoleId('dog'), at: StagePoint(0.8, 0.8)),
              ],
              travel: Travel(
                tile: const ImageBackdrop(DrawingRef('d-tile')),
                screens: 3,
                toward: StageDirection.up,
                travellers: const [RoleId('cat')],
                duration: const Duration(milliseconds: 7000),
                during: const [WaitStep(Duration(milliseconds: 500))],
              ),
            ),
            Scene(
              id: 'four',
              transition: const Pan(
                  toward: StageDirection.down,
                  duration: Duration(milliseconds: 1800)),
              travel: Travel(
                tile: CanvasBackdrop(
                  items: const [
                    BackdropItem(
                        figure: FigureRef('f-bush'), at: StagePoint(0.5, 0.5)),
                  ],
                ),
                screens: 1,
              ),
            ),
          ],
        ),
      ),
    );

/// What format v6 adds to the effects (plan effects-round-2), for a scene where the role `cat`
/// is on stage: a one-segment id, a deep id with a source and settings, an unknown tail, a
/// virtual source, an end by category, a figure effect with settings and a light step's flicker
/// and edge.
List<TimelineStep> everyEffectV6Step() => [
      const StageEffectStep(EffectId('light')),
      StageEffectStep(const EffectId('light:lamp:cold'),
          strength: 0.3,
          source: const LightSourceTarget(LookId('lamp'), index: 1),
          settings: EffectSettings(const {'flicker': 'stutter', 'size': 0.4})),
      const StageEffectStep(EffectIds.light, source: AmbientSource.sky),
      StageEffectStep(const EffectId('weather:storm:sandstorm:far'),
          settings: EffectSettings(const {'more': 'very far away'})),
      const StageEffectEnd(category: 'weather'),
      FigureEffectStep(const RoleId('cat'), EffectIds.figureFloat,
          settings: EffectSettings(const {'height': 0.3})),
      const LightStep(AmbientSource(LookId('scene')), RoleTarget(RoleId('cat')),
          flicker: LookId('stutter'), edge: LookId('hard')),
    ];

/// One step of every lighting kind of format v5 with every target and non-default values, for a
/// scene where the role `cat` is on stage.
List<TimelineStep> everyLightingStep() => [
      const LookStep(
        weather: LookId('stormy'),
        time: LookId('sunset'),
        nightStrength: TimeStrength.soft,
        season: LookId('summer'),
        mood: LookId('exciting'),
        lightSources: LightSources.auto,
        skyBodies: SkyBodies.auto,
        pace: ChangePace.slow,
      ),
      const LookStep(weather: LookId('clear')),
      const GlowStep(LightSourceTarget(LookId('moon'), index: 1),
          strength: LookStrength.off),
      const GlowStep(RoleTarget(RoleId('cat')),
          strength: LookStrength.strong, colour: LookId('changing')),
      const FocusStep(PointTarget(StagePoint(0.4, 0.6)),
          hint: FocusKind.spotlight, strength: LookStrength.soft),
      const LightStep(
          FigureTarget(FigureRef('f-sun')), RoleTarget(RoleId('cat')),
          colour: LookId('pink'), strength: LookStrength.strong),
      const ParticlesStep(ParticlesKind.magic,
          from: RoleTarget(RoleId('cat')),
          to: PointTarget(StagePoint(0.9, 0.2))),
      const ParticlesStep(ParticlesKind.impact,
          from: RoleTarget(RoleId('cat')), directionDeg: 270),
      ParticlesStep(
        ParticlesKind.custom,
        from: const LightSourceTarget(LookId('lamp')),
        strength: LookStrength.soft,
        spec: ParticleSpec(
          preset: const LookId('particles.hearts'),
          shape: ParticleShape.sprite,
          sprite: const FigureRef('f-leaf'),
          colours: const [0xFFFF0000, 0x80FFFFFF],
          source: ParticleSource.edgeTop,
          speed: 120,
          directionDeg: 95.5,
          rate: 10,
          reach: 600,
          lifetime: 4,
          spread: 45,
          gravity: -50,
          size: 60,
          spin: 2,
          burst: true,
          duration: const Duration(milliseconds: 5000),
        ),
      ),
      WashStep(
        WashSpec(
          preset: const LookId('wash.sunsetSky'),
          colours: const [0xFFFF8800, 0xFF8800FF, 0xFF0088FF],
          region: WashRegion.target,
          target: const RoleTarget(RoleId('cat')),
          motion: WashMotion.cycle,
          blend: WashBlend.glow,
          speed: 6,
          angleDeg: 30,
        ),
        strength: 0.4,
      ),
      const LightingEnd(
          kind: LightingKind.glow, target: RoleTarget(RoleId('cat'))),
      const LightingEnd(),
    ];
