// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

const _fixtures = 'test/fixtures/stories/v1';

/// Good fixtures: valid storage documents in the encoder's canonical form.
const goodFixtures = ['minimal.json', 'full.json', 'invalid_script.json'];

const _scene0 = r'$.story.content.script.scenes[0]';

/// Bad fixtures, one defect each, with the problem and path [decodeStory] must report.
const badFixtures = <String, (StoryFormatProblem, String)>{
  'not_an_object.json': (StoryFormatProblem.notAStory, r'$'),
  'wrong_format.json': (StoryFormatProblem.notAStory, r'$.format'),
  'missing_version.json': (StoryFormatProblem.invalid, r'$.version'),
  'newer_version.json': (StoryFormatProblem.newerVersion, r'$.version'),
  'unknown_content_type.json': (
    StoryFormatProblem.invalid,
    r'$.story.content.type'
  ),
  'unknown_step_type.json': (
    StoryFormatProblem.invalid,
    '$_scene0.timeline[0].type'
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
  'unknown_key.json': (StoryFormatProblem.invalid, '$_scene0.onStage[0].size'),
  'bad_color.json': (
    StoryFormatProblem.invalid,
    '$_scene0.backdrop.fill.color'
  ),
  'local_date.json': (StoryFormatProblem.invalid, r'$.story.createdAt'),
  'bad_enum.json': (StoryFormatProblem.invalid, '$_scene0.onStage[0].facing'),
  'null_list.json': (StoryFormatProblem.invalid, '$_scene0.timeline'),
};

/// The parsed JSON of a good fixture.
Object? good(String name) => _read('$_fixtures/good/$name');

/// The parsed JSON of a bad fixture.
Object? bad(String name) => _read('$_fixtures/bad/$name');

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
      content: ScriptedStory(
        StoryScript(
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
              onStage: const [
                Placement(
                    role: RoleId('cat'),
                    at: StagePoint(0.25, 0.75),
                    facing: Facing.left),
              ],
              timeline: [
                const SayStep(Narrator(), 'Once.'),
                const SayStep(RoleSpeaker(RoleId('cat')), 'Meow.',
                    recording: ClipRef('m-1')),
                const EnterStep(RoleId('dog'), StagePoint(0.5, 1),
                    from: StageSide.right,
                    duration: Duration(milliseconds: 1200)),
                const ExitStep(RoleId('dog'),
                    toward: StageSide.left,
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
                      facing: Facing.left),
                ],
              ),
              timeline: const [WaitStep(Duration(seconds: 1))],
            ),
            Scene(
              id: 'three',
              transition: const Curtain(duration: Duration(milliseconds: 2500)),
              backdrop: CanvasBackdrop(fill: const SolidFill(0xFF102030)),
              travel: Travel(
                tile: const ImageBackdrop(DrawingRef('d-tile')),
                screens: 3,
                toward: StageDirection.left,
                duration: const Duration(milliseconds: 7000),
                during: const [WaitStep(Duration(milliseconds: 500))],
              ),
            ),
            Scene(
              id: 'four',
              transition: const Pan(
                  toward: StageDirection.left,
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
