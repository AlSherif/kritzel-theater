// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories.dart';

import '../../test/eval/story_inputs.dart' show storyPrompts;
import '../../test/features/stories/playwright/craft_deck_fixture.dart'
    show shippedCraftDeck;
import '../sample_stories/sample_recipe.dart';

// The test stories' recipes (plan ai-wishes-and-test-stories, Design 7; rewritten on sample
// pack 2 in plan replace-real-drawings): the writer's eval prompts that run on one place,
// written on the sample pack's drawings and stage sets (every device has them), per model.

/// The models the test stories are written with, by the short name in their ids, at
/// [testEffort]: the `story` slot's default (plan replace-real-drawings, Decision 7: Muse Ember
/// only).
const testModels = {
  'muse': 'meta/muse-ember-1.1',
};

const testEffort = 'low';

/// The one extra stage set: the eval's three-screen path over the sample drawings, standing on
/// the shipped plates (`alsoOut` as in the samples' own stage sets: the knights' sun goes out).
/// The dog, the elephant and the knights, as the eval's path (with the tanks' ten findings the
/// request is too long).
const testSetPath = StageSetRecipe(
    'test-set-way',
    [
      (drawing: 'sample-dog', alsoOut: {}),
      (drawing: 'sample-elephant', alsoOut: {}),
      (drawing: 'sample-knights', alsoOut: {5}),
    ],
    title: 'Der Weg zum Fest',
    setting: 'von der Wiese des Hundes über den Elefanten bis zu den Rittern');

/// One test story job: [job] (the eval's prompt id, `kitchen-blank-<tone>` for the blank tone
/// jobs) on [stageSet], with the eval prompt's text ([prompt], null: none) and [tone].
final class TestStoryRecipe {
  const TestStoryRecipe(this.job, this.stageSet, {this.prompt, this.tone});

  final String job;
  final String stageSet;
  final String? prompt;
  final String? tone;

  /// The story's id for the model named [model] (`muse`).
  String storyId(String model) => 'test-$model-$job';

  StoryBrief get brief => StoryBrief(
        prompt: prompt,
        tone: tone,
        stageSets: [StageSetId(stageSet)],
      );
}

String _prompt(String id) => storyPrompts.firstWhere((p) => p.id == id).text;

/// The 17 jobs per model: six one-place prompts on their sample stage sets, the two movement
/// prompts (water, road), the path on [testSetPath], and the kitchen without a prompt in each of
/// the eight tones.
final List<TestStoryRecipe> testStoryRecipes = [
  for (final (job, set) in const [
    ('tanks-party', 'sample-set-tanks'),
    ('dog-ball', 'sample-set-dog'),
    ('knights-storm', 'sample-set-knights'),
    ('elephant-night', 'sample-set-elephant'),
    ('robots-star', 'sample-set-robots'),
    ('kitchen-cake', 'sample-set-kitchen'),
    ('boats-race', 'sample-set-boats'),
    ('street-ride', 'sample-set-street'),
    ('way-invite', 'test-set-way'),
  ])
    TestStoryRecipe(job, set, prompt: _prompt(job)),
  for (final tone in shippedCraftDeck.tones)
    TestStoryRecipe('kitchen-blank-${tone.id}', 'sample-set-kitchen',
        tone: tone.id),
];
