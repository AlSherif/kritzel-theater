// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart'
    show storyTones;

import '../../test/eval/story_inputs.dart' show storyPrompts;
import '../sample_stories/sample_recipe.dart';

// The test stories' recipes (plan ai-wishes-and-test-stories, Design 7): the writer-looks live
// check's write jobs that run on one place, written again on the sample pack's drawings and
// stage sets (every device has them), per model.

/// The models the test stories are written with (the `story` slot's two models), by the short
/// name in their ids, at [testEffort].
const testModels = {
  'muse': 'meta/muse-ember-1.1',
  'haiku': 'anthropic/claude-haiku-5.5',
};

const testEffort = 'low';

/// The one extra stage set: the eval's three-screen path over the sample drawings, standing on
/// the shipped plates (`alsoOut: {}` as the samples' own stage sets).
const testSetPath = StageSetRecipe(
    'test-set-path',
    [
      (drawing: 'sample-animals', alsoOut: {}),
      (drawing: 'sample-cat', alsoOut: {}),
      (drawing: 'sample-owl', alsoOut: {}),
    ],
    title: 'Der Weg zum Fest',
    setting: 'vom Gehege über die Katze bis zur Eule');

/// One test story job: [job] (the eval's prompt id, `room-box-blank-<tone>` for the blank tone
/// jobs) on [stageSet], with the eval prompt's text ([prompt], null: none) and [tone].
final class TestStoryRecipe {
  const TestStoryRecipe(this.job, this.stageSet, {this.prompt, this.tone});

  final String job;
  final String stageSet;
  final String? prompt;
  final String? tone;

  /// The story's id for the model named [model] (`muse`, `haiku`).
  String storyId(String model) => 'test-$model-$job';

  StoryBrief get brief => StoryBrief(
        prompt: prompt,
        tone: tone,
        stageSets: [StageSetId(stageSet)],
      );
}

String _prompt(String id) => storyPrompts.firstWhere((p) => p.id == id).text;

/// The 15 jobs per model: the six one-place prompts on their sample stage sets, the path on
/// [testSetPath], and the room without a prompt in each of the eight tones.
final List<TestStoryRecipe> testStoryRecipes = [
  for (final (job, set) in const [
    ('animals-party', 'sample-set-animals'),
    ('cat-hearts', 'sample-set-cat'),
    ('meadow-storm', 'sample-set-meadow'),
    ('owl-night', 'sample-set-owl'),
    ('princess-heart', 'sample-set-princesses'),
    ('room-box', 'sample-set-room'),
    ('path-invite', 'test-set-path'),
  ])
    TestStoryRecipe(job, set, prompt: _prompt(job)),
  for (final tone in storyTones)
    TestStoryRecipe('room-box-blank-${tone.id}', 'sample-set-room',
        tone: tone.id),
];
