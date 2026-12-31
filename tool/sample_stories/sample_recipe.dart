// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories.dart';

// The sample pack's recipe (plan sample-stories, Decision 1; pack 2 since plan
// replace-real-drawings): which made-up test photos, under which fixed ids, the stage sets made
// from them and the stories written on them, with the polish each story gets after the writer
// (the editor's pure edit operations, recorded as code).

/// The sample pack's version: raise it when samples are added (a newer pack installs only its
/// new ids; a sample already installed is never replaced). Pack 3: the stage sets and stories
/// balanced (plan figure-balancing).
const samplePackVersion = 5;

/// When the samples were made (their creation time in the libraries).
final sampleDate = DateTime.utc(2026, 12, 23);

/// One made-up photo of `test/fixtures/drawings/photos` and its sample drawing's fixed [id].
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
  PhotoRecipe('knights-and-dragon-sideways', 'sample-knights'),
  PhotoRecipe('dog-on-a-rug-sideways', 'sample-dog'),
  PhotoRecipe('painted-elephant-with-balloons', 'sample-elephant'),
  PhotoRecipe('pencil-robots-sideways', 'sample-robots'),
  PhotoRecipe('sea-animals-in-tanks', 'sample-tanks'),
  PhotoRecipe('boy-in-the-kitchen', 'sample-kitchen'),
  PhotoRecipe('boats-on-the-lake', 'sample-boats'),
  PhotoRecipe('street-with-cars-sideways', 'sample-street', familyNames: {
    // The AI left these empty; neutral names that match the figures (finding 9: a child on a
    // bike, 10: a girl on the pavement).
    9: 'das Kind auf dem Rad',
    10: 'das Mädchen am Weg',
  }),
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
  // The sun is drawn (fixed) but taken out: it plays a role (sets, rises).
  StageSetRecipe('sample-set-knights', [
    (drawing: 'sample-knights', alsoOut: {5}),
  ]),
  // The scan read the rug as a meadow ("draußen auf einer Wiese"); the story's wish says "on the
  // rug" (the input check of 2026-12-29, finding 9): the set says what the drawing shows.
  StageSetRecipe('sample-set-dog', [(drawing: 'sample-dog', alsoOut: {})],
      title: 'Der Hund auf dem Teppich', setting: 'drinnen auf einem Teppich'),
  StageSetRecipe(
      'sample-set-elephant', [(drawing: 'sample-elephant', alsoOut: {})]),
  StageSetRecipe(
      'sample-set-robots', [(drawing: 'sample-robots', alsoOut: {})]),
  StageSetRecipe('sample-set-tanks', [(drawing: 'sample-tanks', alsoOut: {})]),
  StageSetRecipe(
      'sample-set-kitchen', [(drawing: 'sample-kitchen', alsoOut: {})]),
  // The scan read the lake as the sea; the stories' wishes say "lake" (finding 9).
  StageSetRecipe('sample-set-boats', [(drawing: 'sample-boats', alsoOut: {})],
      title: 'Ein Tag auf dem See',
      setting: 'am See mit Booten, Ente und Fisch'),
  StageSetRecipe(
      'sample-set-street', [(drawing: 'sample-street', alsoOut: {})]),
  // A voyage over two screens: through the street, then out on the lake.
  StageSetRecipe(
      'sample-set-voyage',
      [
        (drawing: 'sample-street', alsoOut: {}),
        (drawing: 'sample-boats', alsoOut: {}),
      ],
      title: 'Die große Fahrt',
      setting: 'durch die Stadt bis an den See'),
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
    this.speakers = const {},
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

  /// The figure behind a speaker's name in [ownLines] (the picker's pick, ADR-0043): name →
  /// figure id.
  final Map<String, String> speakers;

  /// What it is meant to show (for the report).
  final List<String> showcases;

  Iterable<String> get languages =>
      ownLines.isNotEmpty ? ownLines.keys : prompts.keys;

  String storyId(String language) => '$id-$language';

  StoryBrief brief(String language) => StoryBrief(
        prompt: prompts[language],
        // `Name: words` each, the speaker with the figure picked for the name.
        ownLines: [
          for (final line in ownLinesOf(ownLines[language] ?? const []))
            switch (line.speaker) {
              FigureSpeaks(:final name) when speakers[name] != null =>
                line.withSpeaker(
                    FigureSpeaks(name, ref: FigureRef(speakers[name]!))),
              _ => line,
            },
        ],
        tone: tone,
        genre: genre,
        // A seed only without a prompt (the maker's rule).
        seed: prompts[language] == null ? seed : null,
        stageSets: [StageSetId(stageSet)],
      );
}

const storyRecipes = [
  StoryRecipe('sample-story-knights',
      stageSet: 'sample-set-knights',
      tone: 'dreamy',
      genre: 'fairyTale',
      prompts: {
        'de': 'Die Ritter und der Drache spielen bis zum Abend. Die Sonne geht '
            'unter, es wird Nacht und Sterne funkeln. Alle wünschen sich etwas. '
            'Am Morgen geht die Sonne wieder auf und es wird ein heller Tag.',
        'en': 'The knights and the dragon play until evening. The sun sets, night '
            'falls and stars sparkle. Everyone makes a wish. In the morning the sun '
            'rises again and it becomes a bright day.',
      },
      showcases: [
        'night',
        'day',
        'sparkle',
        'light',
        'fixed figure as a role'
      ]),
  StoryRecipe('sample-story-dog',
      stageSet: 'sample-set-dog',
      tone: 'calm',
      genre: 'rhyme',
      prompts: {
        'de': 'Der kleine Hund wird müde. Wolken ziehen auf, es schneit leise, '
            'und sein Ball rollt zu ihm, bis er auf dem Teppich einschläft.',
        'en':
            'The little dog gets sleepy. Clouds drift in, snow falls softly, and '
                'his ball rolls up to him until he falls asleep on the rug.',
      },
      showcases: [
        'clouds',
        'snow',
        'figure effects'
      ]),
  StoryRecipe('sample-story-elephant',
      stageSet: 'sample-set-elephant',
      tone: 'spooky',
      genre: 'detective',
      prompts: {
        'de':
            'In einer windigen Nacht fliegen die Luftballons davon. Der Elefant '
                'findet heraus, wer das war: Es ist nur der Wind.',
        'en':
            'On a windy night the balloons fly away. The elephant finds out who '
                'did it: it is only the wind.',
      },
      showcases: [
        'night',
        'wind',
        'figure effects'
      ]),
  StoryRecipe('sample-story-robots',
      stageSet: 'sample-set-robots',
      tone: 'funny',
      genre: 'slapstick',
      prompts: {
        'de': 'Der kleine Roboter-Hund kommt von oben hereingeflogen und will '
            'zaubern. Der Zauber geht schief: Der Roboter wird riesig, die Rakete '
            'kommt von unten herauf, und alle lachen.',
        'en': 'The little robot dog flies in from above and wants to do magic. The '
            'spell goes wrong: the robot becomes huge, the rocket comes up from '
            'below, and everyone laughs.',
      },
      showcases: [
        'transformation',
        'entrance from above at a size',
        'entrance from below'
      ]),
  StoryRecipe('sample-story-tanks',
      stageSet: 'sample-set-tanks',
      tone: 'exciting',
      genre: 'fable',
      prompts: {
        'de': 'Im Aquarium flackert die Lampe, und es wird dunkel. Der Krebs '
            'krabbelt aus seinem Becken, und die anderen Tiere bringen ihn '
            'gemeinsam zurück, bevor das Licht wieder angeht.',
        'en': 'In the aquarium the lamp flickers and it gets dark. The crab climbs '
            'out of its tank, and the other animals bring it back together before '
            'the light comes on again.',
      },
      showcases: [
        'light',
        'night',
        'together'
      ]),
  StoryRecipe('sample-story-kitchen',
      stageSet: 'sample-set-kitchen',
      tone: 'sadHopeful',
      genre: 'musical',
      prompts: {
        'de': 'Das Kind ist traurig, weil es draußen regnet und niemand zum '
            'Kuchenessen kommt. Es singt ein Lied mit der Katze, die Lampe geht '
            'an, und am Ende scheint der Mond durchs Fenster.',
        'en': 'The child is sad because it is raining outside and nobody comes to '
            'eat cake. It sings a song with the cat, the lamp turns on, and in the '
            'end the moon shines through the window.',
      },
      showcases: [
        'rain',
        'light',
        'night'
      ]),
  StoryRecipe('sample-story-boats',
      stageSet: 'sample-set-boats',
      tone: 'funny',
      genre: 'fable',
      prompts: {
        'de': 'Die Ente und der Fisch machen ein Wettrennen über den See. Wind '
            'kommt auf, das Segelboot saust vorbei, und am Ende gewinnt das '
            'langsame Ruderboot.',
        'en': 'The duck and the fish race across the lake. The wind comes up, the '
            'sailing boat whizzes past, and in the end the slow rowing boat wins.',
      },
      showcases: [
        'wind',
        'floating',
        'race'
      ]),
  StoryRecipe('sample-story-street',
      stageSet: 'sample-set-street',
      tone: 'exciting',
      genre: 'detective',
      prompts: {
        'de': 'Das Kind auf dem Rad und das Mädchen am Weg wollen den gelben Bus '
            'erwischen. Der Bus fährt los, das rote Auto hupt, und am Ende steigen '
            'beide gerade noch ein.',
        'en': 'The child on the bike and the girl by the road want to catch the '
            'yellow bus. The bus pulls away, the red car honks, and in the end both '
            'just make it on board.',
      },
      showcases: [
        'driving',
        'entrance from the side'
      ]),
  StoryRecipe('sample-story-voyage',
      stageSet: 'sample-set-voyage',
      tone: 'serious',
      genre: 'ballad',
      prompts: {
        'de':
            'Das Kind auf dem Rad macht sich auf eine Reise: durch die Stadt bis '
                'an den See, und dort steigt es ins Ruderboot.',
        'en':
            'The child on the bike sets off on a journey: through the town to the '
                'lake, and there it gets into the rowing boat.',
      },
      showcases: [
        'travel',
        'journey',
        'change of screen'
      ]),
  // The robots' story makes the robot huge (a scale); this one asks for the writer's
  // transformation (a role turning into another figure).
  StoryRecipe('sample-story-spell',
      stageSet: 'sample-set-robots',
      tone: 'funny',
      genre: 'fairyTale',
      prompts: {
        'de': 'Das Alien mit den drei Augen kann zaubern. Es zaubert, und der '
            'Roboter verwandelt sich in die Rakete. Alle staunen. Dann zaubert es '
            'den Roboter wieder zurück.',
        'en': 'The alien with three eyes can do magic. It casts a spell and the robot '
            'turns into the rocket. Everyone is amazed. Then it turns the robot back '
            'again.',
      },
      showcases: [
        'transformation'
      ]),
  StoryRecipe('sample-story-our-lines',
      stageSet: 'sample-set-tanks',
      tone: 'unbearablyBoring',
      ownLines: {
        'de': [
          // The speakers by the names the drawing lists (finding 9: "Krake" was no
          // figure's name).
          'der orange Oktopus: Ich habe meinen Stein verloren.',
          'der rote Krebs: Ich helfe dir suchen.',
          'der orange Oktopus: Da ist er ja, neben der Burg!',
        ],
        'en': [
          'Octopus: I have lost my stone.',
          'Crab: I will help you look.',
          'Octopus: There it is, next to the castle!',
        ],
      },
      speakers: {
        'der orange Oktopus': 'sample-tanks-0',
        'Octopus': 'sample-tanks-0',
        'der rote Krebs': 'sample-tanks-3',
        'Crab': 'sample-tanks-3',
      },
      showcases: [
        'the family\'s own lines'
      ]),
];
