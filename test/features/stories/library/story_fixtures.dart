// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

const _fixtures = 'test/fixtures/stories';

/// Good fixtures of the current version (4): valid storage documents in the encoder's canonical
/// form. The first five are the version 3 fixtures as the migration writes them (only the
/// version changes); `every_feature_v3` is [everyTypeStory]; `unknown_parts` holds what this
/// version doesn't know at every level (ADR-0026: an unknown mark, mood, step and keys).
const goodFixtures = [
  ...v3GoodFixtures,
  'unknown_parts.json',
];

/// Good fixtures of version 3: each migrates to the version 4 fixture of the same name.
const v3GoodFixtures = [
  'minimal.json',
  'full.json',
  'invalid_script.json',
  'every_feature.json',
  'every_feature_v3.json',
];

/// A document of a newer version (5) whose known parts read: unknown keys, a mark, a style, an
/// unknown step and a known step that doesn't read here (ADR-0026, rule 2).
const newerFixture = 'newer_version.json';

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

/// Bad fixtures of the current version (4).
const badFixtures = <String, (StoryFormatProblem, String)>{
  ..._sharedBad,
  ..._sinceV2Bad,
  ..._sinceV3Bad,
  'bad_mark.json': (StoryFormatProblem.invalid, r'$.story.marks[0]'),
  'too_many_marks.json': (StoryFormatProblem.invalid, r'$.story.marks'),
  // A newer document whose known parts don't read (ADR-0026, rule 2).
  'newer_broken.json': (StoryFormatProblem.newerVersion, r'$.story.title'),
};

/// Bad fixtures of version 3. Its `newer_version.json` (a version 3 story claiming version 4)
/// is now a good version 4 document (tested apart).
const v3BadFixtures = <String, (StoryFormatProblem, String)>{
  ..._sharedBad,
  ..._strictBad,
  ..._sinceV2Bad,
  ..._sinceV3Bad,
  'unknown_mark.json': (StoryFormatProblem.invalid, r'$.story.marks[0]'),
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
Object? good(String name, {int version = 4}) =>
    _read('$_fixtures/v$version/good/$name');

/// The parsed JSON of a bad fixture of [version].
Object? bad(String name, {int version = 4}) =>
    _read('$_fixtures/v$version/bad/$name');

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
                const EnterStep(RoleId('dog'), StagePoint(0.5, 1),
                    from: StageDirection.up,
                    scale: 0.5,
                    duration: Duration(milliseconds: 1200)),
                const ExitStep(RoleId('dog'),
                    toward: StageDirection.down,
                    duration: Duration(milliseconds: 900)),
                const MoveStep(RoleId('cat'), StagePoint(0, 0.5),
                    duration: Duration(milliseconds: 700)),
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
                const FigureEffectStep(RoleId('cat'), FigureEffectKind.fallOver,
                    strength: 0.9,
                    direction: StageSide.left,
                    duration: Duration(milliseconds: 1000)),
                const FigureEffectStep(RoleId('cat'), FigureEffectKind.rest),
                const TransformStep(RoleId('cat'), FigureRef('f-tiger'),
                    look: TransformLook.spin,
                    duration: Duration(milliseconds: 1500)),
                const StageEffectStep(StageEffectKind.sparkle,
                    target: RoleId('cat'),
                    intensity: 0.3,
                    colour: 0xFFFFC94D,
                    at: StagePoint(0.5, 0.25),
                    direction: 82.5,
                    duration: Duration(milliseconds: 2000)),
                const StageEffectStep(StageEffectKind.rain),
                const StageEffectEnd(StageEffectKind.rain),
                const StageEffectEnd(),
              ],
            ),
            Scene(
              id: 'two',
              transition: const Fade(duration: Duration(milliseconds: 1500)),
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
              transition: const Curtain(duration: Duration(milliseconds: 2500)),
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
