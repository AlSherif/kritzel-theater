// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories.dart';

// The sample pack's recipe (plan sample-stories, Decision 1): which real photos, under which
// fixed ids, the stage sets made from them and the stories written on them, with the polish
// each story gets after the writer (the editor's pure edit operations, recorded as code).

/// The sample pack's version: raise it when samples are added (a newer pack installs only its
/// new ids; a sample already installed is never replaced).
const samplePackVersion = 1;

/// When the samples were made (their creation time in the libraries).
final sampleDate = DateTime.utc(2026, 12, 20);

/// One real photo of `test/fixtures/drawings/real` and its sample drawing's fixed [id].
/// [familyNames]: names the family gives figures by finding index (the AI left them empty).
final class PhotoRecipe {
  const PhotoRecipe(this.photo, this.id, {this.familyNames = const {}});

  final String photo;
  final String id;
  final Map<int, String> familyNames;

  /// The fixed id of the cut-out showing finding [finding].
  String figure(int finding) => '$id-$finding';
}

const photoRecipes = [
  PhotoRecipe('family-on-meadow-sideways', 'sample-meadow', familyNames: {
    // The AI left these empty; neutral names that match the figures (finding 1: a girl with a
    // high ponytail, 2: a child in a blue top, 3 and 4: two small girls in pink).
    1: 'das Mädchen mit dem hohen Zopf',
    2: 'das Kind in Blau',
    3: 'die kleine Schwester',
    4: 'die ganz kleine Schwester',
  }),
  PhotoRecipe('cat-by-tree-sideways', 'sample-cat'),
  PhotoRecipe('painted-owl-on-branch', 'sample-owl'),
  PhotoRecipe('pencil-princesses-sideways', 'sample-princesses'),
  PhotoRecipe('animals-in-enclosures', 'sample-animals'),
  PhotoRecipe('girl-in-her-room', 'sample-room'),
];

PhotoRecipe photoRecipe(String id) =>
    photoRecipes.firstWhere((p) => p.id == id);

/// One screen of a sample stage set: the sample drawing [drawing], its movable figures and
/// actors taken out as the AI scan's draft suggests, plus the fixed ones of [alsoOut] (finding
/// indexes; the family taps them in "stage set from an image").
typedef ScreenRecipe = ({String drawing, Set<int> alsoOut});

/// A sample stage set: fixed [id], its [screens] in path order (joined by ways to the right, as
/// "make a stage set" from several images joins them), its title and setting from the first
/// screen's drawing description unless given.
final class StageSetRecipe {
  const StageSetRecipe(this.id, this.screens, {this.title, this.setting});

  final String id;
  final List<ScreenRecipe> screens;
  final String? title;
  final String? setting;
}

const stageSetRecipes = [
  // The sun is painted (fixed) but taken out: it plays a role (rises, sets).
  StageSetRecipe('sample-set-meadow', [
    (drawing: 'sample-meadow', alsoOut: {5}),
  ]),
  StageSetRecipe('sample-set-cat', [(drawing: 'sample-cat', alsoOut: {})]),
  StageSetRecipe('sample-set-owl', [(drawing: 'sample-owl', alsoOut: {})]),
  StageSetRecipe(
      'sample-set-princesses', [(drawing: 'sample-princesses', alsoOut: {})]),
  StageSetRecipe(
      'sample-set-animals', [(drawing: 'sample-animals', alsoOut: {})]),
  StageSetRecipe('sample-set-room', [(drawing: 'sample-room', alsoOut: {})]),
  // A journey over three screens.
  StageSetRecipe(
      'sample-set-journey',
      [
        (drawing: 'sample-meadow', alsoOut: {5}),
        (drawing: 'sample-animals', alsoOut: {}),
        (drawing: 'sample-room', alsoOut: {}),
      ],
      title: 'Die große Reise',
      setting: 'von der Wiese zu den Tieren und nach Hause'),
];

/// A sample story, written once per language of [prompts] (or [ownLines]) on [stageSet] with
/// the writer inputs the family can pick. Its ids are `<id>-<language>`.
final class StoryRecipe {
  const StoryRecipe(
    this.id, {
    required this.stageSet,
    this.tone,
    this.genre,
    this.seed,
    this.prompts = const {},
    this.ownLines = const {},
    this.showcases = const [],
  });

  final String id;
  final String stageSet;
  final String? tone;
  final String? genre;
  final String? seed;

  /// The family's wish per language (`de`, `en`).
  final Map<String, String> prompts;

  /// The family's own lines per language (the own lines mode), `Name: line` each.
  final Map<String, List<String>> ownLines;

  /// What it is meant to show (for the report).
  final List<String> showcases;

  Iterable<String> get languages =>
      ownLines.isNotEmpty ? ownLines.keys : prompts.keys;

  String storyId(String language) => '$id-$language';

  StoryBrief brief(String language) => StoryBrief(
        prompt: prompts[language],
        ownLines: ownLines[language] ?? const [],
        tone: tone,
        genre: genre,
        // A seed only without a prompt (the maker's rule).
        seed: prompts[language] == null ? seed : null,
        stageSets: [StageSetId(stageSet)],
      );
}

const storyRecipes = [
  StoryRecipe('sample-story-meadow',
      stageSet: 'sample-set-meadow',
      tone: 'dreamy',
      genre: 'fairyTale',
      prompts: {
        'de': 'Die große Sonne geht am Abend unter, es wird Nacht und Sterne '
            'funkeln. Die fünf Freunde wünschen sich etwas. Am Morgen geht die '
            'Sonne wieder auf und es wird ein heller Tag.',
        'en': 'The big sun sets in the evening, night falls and stars sparkle. '
            'The five friends make a wish. In the morning the sun rises again '
            'and it becomes a bright day.',
      },
      showcases: [
        'night',
        'day',
        'sparkle',
        'light',
        'fixed figure as a role'
      ]),
  StoryRecipe('sample-story-cat',
      stageSet: 'sample-set-cat',
      tone: 'calm',
      genre: 'rhyme',
      prompts: {
        'de':
            'Die kleine Katze wird müde. Wolken ziehen auf, es schneit leise, '
                'und die Herzen schweben um sie herum, bis sie einschläft.',
        'en': 'The little cat gets sleepy. Clouds drift in, snow falls softly, '
            'and the hearts float around her until she falls asleep.',
      },
      showcases: [
        'clouds',
        'snow',
        'figure effects'
      ]),
  StoryRecipe('sample-story-owl',
      stageSet: 'sample-set-owl',
      tone: 'spooky',
      genre: 'detective',
      prompts: {
        'de': 'In einer windigen Nacht fallen die Blätter vom Ast. Die Eule '
            'findet heraus, wer das war: Es ist nur der Wind.',
        'en': 'On a windy night the leaves fall from the branch. The owl finds '
            'out who did it: it is only the wind.',
      },
      showcases: [
        'night',
        'wind',
        'figure effects'
      ]),
  StoryRecipe('sample-story-princesses',
      stageSet: 'sample-set-princesses',
      tone: 'funny',
      genre: 'slapstick',
      prompts: {
        'de': 'Die ganz kleine Figur kommt von oben hereingeflogen und will '
            'zaubern. Der Zauber geht schief: Eine Prinzessin wird riesig, '
            'das große Herz kommt von unten herauf, und alle lachen.',
        'en': 'The very small figure flies in from above and wants to do magic. '
            'The spell goes wrong: a princess becomes huge, the big heart comes '
            'up from below, and everyone laughs.',
      },
      showcases: [
        'transformation',
        'entrance from above at a size',
        'entrance from below'
      ]),
  StoryRecipe('sample-story-animals',
      stageSet: 'sample-set-animals',
      tone: 'exciting',
      genre: 'fable',
      prompts: {
        'de': 'Ein Gewitter zieht auf: Regen und Wind. Hoppel hüpft aus dem '
            'Gehege, und die anderen Tiere bringen ihn gemeinsam zurück, bevor '
            'der Regen stärker wird.',
        'en': 'A storm comes up: rain and wind. Hoppel hops out of the '
            'enclosure, and the other animals bring him back together before '
            'the rain gets stronger.',
      },
      showcases: [
        'rain',
        'wind'
      ]),
  StoryRecipe('sample-story-room',
      stageSet: 'sample-set-room',
      tone: 'sadHopeful',
      genre: 'musical',
      prompts: {
        'de': 'Das Mädchen ist traurig, weil es draußen regnet. Es singt ein '
            'Lied, die kleine Lampe geht an, und am Ende scheint wieder die '
            'Sonne durchs Fenster.',
        'en': 'The girl is sad because it is raining outside. She sings a song, '
            'the little lamp turns on, and in the end the sun shines through '
            'the window again.',
      },
      showcases: [
        'rain',
        'light',
        'day'
      ]),
  StoryRecipe('sample-story-journey',
      stageSet: 'sample-set-journey',
      tone: 'serious',
      genre: 'ballad',
      prompts: {
        'de': 'Die große Schwester macht sich auf eine Reise: von der Wiese zu '
            'den Tieren im Gehege und dann nach Hause in ihr Zimmer.',
        'en': 'The big sister sets off on a journey: from the meadow to the '
            'animals in their enclosure and then home to her room.',
      },
      showcases: [
        'travel',
        'journey',
        'change of screen'
      ]),
  // The princesses' story makes a princess huge (a scale); this one asks for the writer's
  // transformation (a role turning into another figure).
  StoryRecipe('sample-story-magic',
      stageSet: 'sample-set-princesses',
      tone: 'funny',
      genre: 'fairyTale',
      prompts: {
        'de': 'Die ganz kleine Figur ist eine Zauberin. Sie zaubert, und die '
            'Prinzessin mit Tasche verwandelt sich in das große Herz. Alle '
            'staunen. Dann zaubert sie die Prinzessin wieder zurück.',
        'en': 'The very small figure is a sorceress. She casts a spell and the '
            'princess with the bag turns into the big heart. Everyone is amazed. '
            'Then she turns the princess back again.',
      },
      showcases: [
        'transformation'
      ]),
  StoryRecipe('sample-story-own-lines',
      stageSet: 'sample-set-animals',
      tone: 'unbearablyBoring',
      ownLines: {
        'de': [
          'Hoppel: Ich habe meine Karotte verloren.',
          'Quaki: Quak! Ich helfe dir suchen.',
          'Hoppel: Da ist sie ja, in der rosa Kiste!',
        ],
        'en': [
          'Hoppel: I have lost my carrot.',
          'Quaki: Croak! I will help you look.',
          'Hoppel: There it is, in the pink box!',
        ],
      },
      showcases: [
        'the family\'s own lines'
      ]),
];
