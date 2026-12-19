// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_response.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../support/real_photos.dart';

// The story spike's inputs (plan story-generation-spike, Decision 1): stage sets built offline
// from the six real photos with the default scan model's recorded answers
// (`docs/evaluations/ai-scan/meta-muse-ember-1.1-minimal/`), described as text the way a story
// request would carry them. No network, no image is sent: the photos only give the sheets'
// sizes (for the places on the stage) and, in the developer player's bundle, the cut-outs.

/// The recorded scan answers the inputs are built from (the confirmed default model).
const storyScanAnswers = 'docs/evaluations/ai-scan/meta-muse-ember-1.1-minimal';

/// A figure of the inputs: one finding of a photo's recorded scan answer, with the metadata the
/// app keeps for it and where it stands on a stage that shows its photo contained and centred.
final class InputFigure {
  InputFigure({
    required this.photo,
    required this.finding,
    required this.data,
    required this.x,
    required this.y,
    required this.scale,
  });

  final String photo;

  /// Index of the finding in the photo's answer.
  final int finding;
  final FigureFinding data;

  /// Centre, foot line (0..1 of the stage) and size (1 = 0.35 of the stage height) at its
  /// original place, as `originalPlace` of drawings computes it.
  final double x, y, scale;

  /// The id the story request uses for it, e.g. `animals-in-enclosures/2`.
  String get id => '$photo/$finding';

  String get name => data.name ?? '';
  DefaultRole get role => data.role ?? DefaultRole.fixed;
  bool get makesSounds => data.makesSounds ?? role == DefaultRole.actor;

  /// Live in a stage set made from its photo: taken out of the plate (actors and movable ones;
  /// plan stage-set-drafts, Decision 1).
  bool get takenOut => role != DefaultRole.fixed;

  /// Looks left or right on stage as drawn.
  String get looks => switch (data.orientation) {
        final o? when o.view == FigureView.side =>
          o.drawnLook == StageFacing.left ? 'left' : 'right',
        final o? => o.view.name,
        null => 'unknown',
      };
}

/// One photo's figures and stage set metadata.
final class InputPhoto {
  InputPhoto(this.name, this.analysis, this.width, this.height);

  final String name;
  final DrawingAnalysis analysis;

  /// The straightened sheet's size in pixels.
  final int width, height;

  late final List<InputFigure> figures = [
    for (final (i, f) in analysis.figures.indexed)
      if (f.box case final box?) _figure(i, f, box),
  ];

  InputFigure _figure(int i, FigureFinding f, NormRect box) {
    // `originalPlace` (drawings, stage_layout.dart) in normalized sheet coordinates.
    const stageWidth = StageFrame.aspectRatio;
    final fit = math.min(stageWidth / width, 1 / height);
    final left = (stageWidth - width * fit) / 2;
    final top = (1 - height * fit) / 2;
    return InputFigure(
      photo: name,
      finding: i,
      data: f,
      x: ((left + (box.x0 + box.x1) / 2 * width * fit) / stageWidth)
          .clamp(0.0, 1.0),
      y: (top + box.y1 * height * fit).clamp(0.0, 1.0),
      scale: ((box.y1 - box.y0) * height * fit / StageFrame.figureHeightShare)
          .clamp(LayoutLimits.minScale, LayoutLimits.maxScale),
    );
  }

  String? get title => analysis.drawing.stageSetTitle;
  String? get setting => analysis.drawing.setting;
}

/// Loads the six photos' recorded answers and the straightened sheets' sizes.
List<InputPhoto> loadInputPhotos() => [
      for (final truth in loadTruth())
        () {
          final file = File('$storyScanAnswers/${truth.name}.json');
          final json =
              jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
          final analysis = parseScan(json['raw']! as Map<String, Object?>,
              model: (json['answeredBy'] ?? json['model'])! as String,
              language: 'de');
          final sheet = cv.imdecode(truth.straightened(), cv.IMREAD_COLOR);
          try {
            return InputPhoto(truth.name, analysis, sheet.cols, sheet.rows);
          } finally {
            sheet.dispose();
          }
        }(),
    ];

/// A place a scene can play on: a screen of a stage set (its photo's plate with the figures
/// taken out, [placed] where they were drawn), or a background from the library or the scan
/// (the plate, nothing placed).
final class InputPlace {
  InputPlace(
      {required this.id,
      required this.photo,
      this.placed = const [],
      this.way,
      this.label});

  /// `s1`, `s2` … for screens, `b1` … for backgrounds.
  final String id;
  final InputPhoto photo;

  /// The live figures standing on this screen when a scene starts on it.
  final List<InputFigure> placed;

  /// The way in from the previous screen (`right`), null for the first screen or a background.
  final String? way;
  final String? label;

  /// What is painted into the place (fixed figures and anything not taken out).
  List<InputFigure> get painted => [
        for (final f in photo.figures)
          if (!placed.contains(f) && !f.takenOut) f,
      ];
}

/// What a story request starts from (question 3).
enum InputKind {
  /// A stage set of one screen, made from one photo (the scan's draft).
  stageSet,

  /// A stage set of several screens, joined by ways (a wide stage set).
  path,

  /// Only a prompt: the family's whole library (every background and figure) to choose from.
  library,

  /// Photos from a scan without a stage set: their figures and backgrounds to choose from.
  photos,
}

/// One story input: places, figures to cast, and optional character links.
final class StoryInput {
  StoryInput({
    required this.id,
    required this.kind,
    required this.places,
    required this.figures,
    this.title,
    this.setting,
    this.sameBeing = const [],
  });

  final String id;
  final InputKind kind;
  final List<InputPlace> places;

  /// The figures a story may cast (live ones; for library and photos also fixed ones).
  final List<InputFigure> figures;
  final String? title;
  final String? setting;

  /// Character links set by hand: these figures are the same being (question 7).
  final List<List<InputFigure>> sameBeing;

  InputFigure? figure(String id) =>
      _allFigures.where((f) => f.id == id).firstOrNull;

  late final List<InputFigure> _allFigures = {
    ...figures,
    for (final p in places) ...[...p.placed, ...p.photo.figures],
  }.toList();

  InputPlace? place(String id) => places.where((p) => p.id == id).firstOrNull;
}

/// The nine inputs (Decision 1): one stage set per photo, a stage set of three screens, the
/// whole library ("prompt only") and two photos without a stage set, with a character link.
List<StoryInput> buildInputs(List<InputPhoto> photos) {
  InputPhoto photo(String name) => photos.firstWhere((p) => p.name == name);
  InputFigure named(String photoName, String name) =>
      photo(photoName).figures.firstWhere((f) => f.name == name);
  List<InputFigure> live(InputPhoto p) => [
        for (final f in p.figures)
          if (f.takenOut) f
      ];

  final single = [
    for (final p in photos)
      StoryInput(
        id: p.name,
        kind: InputKind.stageSet,
        title: p.title,
        setting: p.setting,
        places: [InputPlace(id: 's1', photo: p, placed: live(p))],
        figures: live(p),
      ),
  ];
  final pathPhotos = [
    photo('animals-in-enclosures'),
    photo('cat-by-tree-sideways'),
    photo('painted-owl-on-branch'),
  ];
  final path = StoryInput(
    id: 'path-three-screens',
    kind: InputKind.path,
    // A draft from several images takes the first hinted title and setting.
    title: pathPhotos.first.title,
    setting: pathPhotos.first.setting,
    places: [
      for (final (i, p) in pathPhotos.indexed)
        InputPlace(
            id: 's${i + 1}',
            photo: p,
            placed: live(p),
            way: i == 0 ? null : 'right'),
    ],
    figures: [for (final p in pathPhotos) ...live(p)],
  );
  final library = StoryInput(
    id: 'library-prompt-only',
    kind: InputKind.library,
    places: [
      for (final (i, p) in photos.indexed)
        InputPlace(id: 'b${i + 1}', photo: p, label: p.title),
    ],
    figures: [
      for (final p in photos) ...p.figures.where((f) => f.takenOut),
    ],
  );
  final scanPhotos = [
    photo('family-on-meadow-sideways'),
    photo('girl-in-her-room'),
  ];
  final scan = StoryInput(
    id: 'photos-without-stage-set',
    kind: InputKind.photos,
    places: [
      for (final (i, p) in scanPhotos.indexed)
        InputPlace(id: 'b${i + 1}', photo: p, label: p.title),
    ],
    figures: [for (final p in scanPhotos) ...p.figures],
    sameBeing: [
      [
        named('family-on-meadow-sideways', 'die große Schwester'),
        named('girl-in-her-room', 'das Mädchen'),
      ],
    ],
  );
  return [...single, path, library, scan];
}

/// What a writer input of the story modifiers spike is (plan story-modifiers-spike, Decision 1).
enum ModifierKind {
  /// How the story feels (funny, calm …); maps to the script's `StoryMood`.
  tone,

  /// What kind of story it is (fairy tale, adventure …); no script field.
  genre,

  /// A prepared story idea for a family without a prompt ("a lost thing is found").
  seed,
}

/// One writer input the family can pick: its id, its labels and the instruction text the
/// writer sends (English, like every model instruction).
final class StoryModifier {
  const StoryModifier(this.kind, this.id,
      {required this.en, required this.de, required this.instruction});

  final ModifierKind kind;

  /// Stable id (stored with a story's brief, plan script-format-v3).
  final String id;

  /// The label the family sees, in English and German.
  final String en, de;

  /// What the request says about it.
  final String instruction;
}

/// A family-like prompt (Decision 2) and the change requests for its change round. The story
/// modifiers spike adds a [tone], a [genre] and a [seed], and an empty [text] for a family
/// that gave no prompt.
final class StoryPrompt {
  const StoryPrompt(this.id, this.input, this.language, this.text,
      {this.tests = const [],
      this.changes = const [],
      this.tone,
      this.genre,
      this.seed});

  final String id;
  final String input;

  /// `de` or `en`: the story's language.
  final String language;

  /// The family's prompt; empty when the family gave none.
  final String text;

  /// The writer inputs the family picked (story modifiers spike), each optional.
  final StoryModifier? tone, genre, seed;

  /// What the prompt tests (questions 2, 3, 7, 8), for the report.
  final List<String> tests;

  /// Change requests: `first` (the first scene), `last` (the last scene) → the request.
  final List<({String at, String request})> changes;
}

/// The prompts, two or three per input, in German and English. Synthetic, written for the
/// spike; no child wrote them.
const storyPrompts = [
  StoryPrompt('room-box', 'girl-in-her-room', 'de',
      'Das Mädchen findet in der kleinen Kiste etwas Überraschendes. Lustig, mit einem kleinen Lied am Ende.',
      tests: [
        'plot',
        'mood'
      ],
      changes: [
        (at: 'first', request: 'Mach den Anfang spannender.'),
        (
          at: 'last',
          request: 'Das Lied soll kürzer sein, und das Mädchen tanzt dazu.'
        ),
      ]),
  StoryPrompt('room-screen', 'girl-in-her-room', 'de',
      'Der Bildschirm wacht auf und erzählt dem Mädchen einen Witz.',
      tests: ['role change: a fixed figure speaks']),
  StoryPrompt('room-goodnight', 'girl-in-her-room', 'en',
      'A calm bedtime story: the girl says goodnight to every thing in her room.',
      tests: [
        'English story from German metadata',
        'mood'
      ],
      changes: [
        (at: 'first', request: 'The girl should yawn and stretch first.'),
        (at: 'last', request: 'End with the lamp going dark.'),
      ]),
  StoryPrompt('animals-party', 'animals-in-enclosures', 'de',
      'Die Tiere feiern ein Fest, aber Quaki kommt zu spät. Alle Tiere sollen etwas sagen.',
      tests: [
        'five actors (cast cap)',
        'plot'
      ],
      changes: [
        (at: 'first', request: 'Hoppel soll das Fest ankündigen.'),
        (at: 'last', request: 'Am Ende hüpfen alle vor Freude.'),
      ]),
  StoryPrompt('animals-lines', 'animals-in-enclosures', 'en',
      'Hoppel says: "Who wants to play hide and seek?" Then Quaki says: "Me! I will count to three!" The others hide.',
      tests: ['exact lines', 'German names in an English story']),
  StoryPrompt('cat-hearts', 'cat-by-tree-sideways', 'de',
      'Die kleine Katze verliert ihre Herzen und sucht sie überall.',
      tests: [
        'plot',
        'movable props'
      ],
      changes: [
        (
          at: 'first',
          request: 'Ein Herz soll wegfliegen statt herunterfallen.'
        ),
        (at: 'last', request: 'Die Katze bedankt sich bei den Herzen.'),
      ]),
  StoryPrompt('cat-float', 'cat-by-tree-sideways', 'en',
      'The cat is sleepy; the hearts float up into the sky one by one.',
      tests: ['vertical motion', 'mood']),
  StoryPrompt('meadow-storm', 'family-on-meadow-sideways', 'de',
      'Ein Picknick auf der Wiese, dann zieht ein Gewitter auf, und danach kommt die Sonne wieder.',
      tests: [
        'weather and background change',
        'unnamed figures',
        'five actors'
      ],
      changes: [
        (at: 'first', request: 'Die Figuren sollen sich zuerst Namen geben.'),
        (at: 'last', request: 'Der Regenbogen soll am Ende etwas sagen.'),
      ]),
  StoryPrompt('meadow-dance', 'family-on-meadow-sideways', 'en',
      'The big sister teaches the little ones a dance.',
      tests: ['unnamed figures', 'movement']),
  StoryPrompt('owl-night', 'painted-owl-on-branch', 'de',
      'Die Eule schläft, der Wind weht die Blätter weg, die Eule wacht auf. Dann wird es Nacht.',
      tests: [
        'day to night',
        'wind effect'
      ],
      changes: [
        (at: 'first', request: 'Die Eule soll im Schlaf schnarchen.'),
        (
          at: 'last',
          request: 'Die Blätter kommen zurück und sagen gute Nacht.'
        ),
      ]),
  StoryPrompt('owl-branch', 'painted-owl-on-branch', 'en',
      'The branch is grumpy and talks to the owl.',
      tests: ['role change: a fixed figure speaks']),
  StoryPrompt('princess-heart', 'pencil-princesses-sideways', 'de',
      'Die Prinzessinnen suchen das große Herz. Das gerahmte Gesicht an der Wand gibt ihnen Tipps.',
      tests: [
        'role change: a fixed figure speaks',
        'five actors'
      ],
      changes: [
        (
          at: 'first',
          request: 'Die ganz kleine Figur soll das Herz zuerst vermissen.'
        ),
        (at: 'last', request: 'Alle verbeugen sich am Ende.'),
      ]),
  StoryPrompt('princess-tea', 'pencil-princesses-sideways', 'en',
      'A royal tea party where the tiny one wants to be heard.',
      tests: ['five actors', 'mood']),
  StoryPrompt('path-invite', 'path-three-screens', 'de',
      'Hoppel wandert von seinem Gehege zur Katze und dann zur Eule, um alle zu seinem Fest einzuladen.',
      tests: [
        'several screens',
        'journey (scrolling)'
      ],
      changes: [
        (
          at: 'first',
          request: 'Hoppel soll sich vorher von Quaki verabschieden.'
        ),
        (at: 'last', request: 'Die Eule soll zuerst nicht aufwachen wollen.'),
      ]),
  StoryPrompt('path-lost', 'path-three-screens', 'en',
      'Quaki gets lost and asks the cat and the owl for the way home.',
      tests: ['several screens', 'a role across screens']),
  StoryPrompt('library-frog', 'library-prompt-only', 'de',
      'Eine Geschichte über den Frosch Quaki, der von der Prinzessin mit Tasche geküsst wird und sich in die große Figur mit Krone verwandelt.',
      tests: [
        'prompt only',
        'transformation (a role changes its figure)'
      ],
      changes: [
        (at: 'first', request: 'Quaki soll traurig sein, weil er allein ist.'),
        (at: 'last', request: 'Die Verwandlung soll mit Glitzern passieren.'),
      ]),
  StoryPrompt('library-winter', 'library-prompt-only', 'en',
      'Make a story about friendship in winter.',
      tests: ['prompt only', 'a setting no background has (winter)']),
  StoryPrompt('scan-home', 'photos-without-stage-set', 'de',
      'Die große Schwester kommt von der Wiese nach Hause in ihr Zimmer und erzählt, was sie erlebt hat.',
      tests: [
        'photos without a stage set',
        'same being across photos'
      ],
      changes: [
        (
          at: 'first',
          request: 'Auf der Wiese soll sie sich von den anderen verabschieden.'
        ),
        (at: 'last', request: 'Im Zimmer soll sie die Kiste öffnen.'),
      ]),
  StoryPrompt('scan-dream', 'photos-without-stage-set', 'en',
      'The girl dreams she is outside on the meadow with her family.',
      tests: ['photos without a stage set', 'same being across photos']),
];
