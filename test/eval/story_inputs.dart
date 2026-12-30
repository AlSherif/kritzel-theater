// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_response.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_from_pictures_use_case.dart'
    show balancedParts, takenOutFigures;
import 'package:kritzel_theater/features/stories/stage_sets/domain/start_size.dart'
    show StartSize, startSizeOf;
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../support/test_photos.dart';

// The story spike's inputs (plan story-generation-spike, Decision 1): stage sets built offline
// from the test photos (the eight drawings of the sample pack, [storyPhotoNames]) with the
// default scan model's recorded answers (`scanAnswersDir`), described as text the way a story
// request would carry them. No network, no image is sent: the photos only give the sheets'
// sizes (for the places on the stage) and, in the developer player's bundle, the cut-outs.

/// The photos the inputs are built from: the eight drawings of sample pack 2 (plan
/// replace-real-drawings), in this order.
const storyPhotoNames = [
  'knights-and-dragon-sideways',
  'dog-on-a-rug-sideways',
  'painted-elephant-with-balloons',
  'pencil-robots-sideways',
  'sea-animals-in-tanks',
  'boy-in-the-kitchen',
  'boats-on-the-lake',
  'street-with-cars-sideways',
];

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
    double? drawnScale,
  }) : drawnScale = drawnScale ?? scale;

  final String photo;

  /// Index of the finding in the photo's answer.
  final int finding;
  final FigureFinding data;

  /// Centre, foot line (0..1 of the stage) and size (1 = 0.35 of the stage height) where it
  /// stands in a stage set made from its photo: a figure taken out ([takenOut]) at its
  /// original place, balanced as the app's "make a stage set" balances it
  /// ([InputPhoto.figures]); one painted into the plate where it was drawn, as `originalPlace`
  /// of drawings computes it.
  final double x, y, scale;

  /// Its size as drawn (`originalPlace`'s scale), before the balancing: for reports only, no
  /// request carries it.
  final double drawnScale;

  /// The id the story request uses for it, e.g. `sea-animals-in-tanks/2`.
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

  /// The findings as drawn ([_figure]), the taken-out ones then placed and balanced by the
  /// app's own functions (`StageSetFromPictures.choose`: [takenOutFigures], then
  /// [balancedParts] with the `huge` size classes), on the findings' boxes as the cut-outs'
  /// boxes and the whole sheet as the plate. Without it the writer would get the sizes as
  /// drawn, which the app never sends (46 of the five-writer run's 71 stories had a figure
  /// over the balancing's height limit).
  late final List<InputFigure> figures = _asInAStageSet([
    for (final (i, f) in analysis.figures.indexed)
      if (f.box case final box?) _figure(i, f, box),
  ]);

  List<InputFigure> _asInAStageSet(List<InputFigure> drawn) {
    final at = DateTime.utc(2026, 12, 30);
    final drawing = Drawing(
        id: DrawingId(name), createdAt: at, widthPx: width, heightPx: height);
    final live = [
      for (final f in drawn)
        if (f.takenOut) f
    ];
    final cutOuts = [
      for (final f in live)
        () {
          final box = f.data.box!;
          final x = (box.x0 * width).round().clamp(0, width - 1);
          final y = (box.y0 * height).round().clamp(0, height - 1);
          return Figure(
            id: FigureId(f.id),
            drawing: drawing.id,
            defaultRole: f.role,
            makesSounds: f.makesSounds,
            box: PixelBox(
              x: x,
              y: y,
              width: ((box.x1 - box.x0) * width).round().clamp(1, width - x),
              height: ((box.y1 - box.y0) * height).round().clamp(1, height - y),
            ),
            createdAt: at,
          );
        }(),
    ];
    final plate = Figure(
      id: FigureId('plate:$name'),
      drawing: drawing.id,
      defaultRole: DefaultRole.fixed,
      box: PixelBox(x: 0, y: 0, width: width, height: height),
      createdAt: at,
    );
    final parts = balancedParts(
      plate,
      cutOuts,
      takenOutFigures(drawing, cutOuts, {for (final f in cutOuts) f.id}),
      huge: {
        for (final f in live)
          if (startSizeOf(f.data.sizeClass?.name) == StartSize.huge)
            FigureId(f.id),
      },
    );
    final placed = {for (final p in parts) p.figure.id: p};
    return [
      for (final f in drawn)
        switch (placed[f.id]) {
          final p? => InputFigure(
              photo: f.photo,
              finding: f.finding,
              data: f.data,
              x: p.x,
              y: p.y,
              scale: p.scale,
              drawnScale: f.scale),
          null => f,
        },
    ];
  }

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

/// Loads the photos' recorded answers ([storyPhotoNames]; on another `KRITZEL_PHOTOS_DIR` every
/// photo there; with [names], those photos of the folder) and the straightened sheets' sizes.
/// The answers are the ones recorded in [language] ([scanAnswersDirOf]): a story's inputs are
/// in the story's language (plan eval-inputs; the older evals' German default stays).
List<InputPhoto> loadInputPhotos(
        {Set<String>? names, String language = 'de'}) =>
    [
      for (final truth in loadTruth().where((t) => names != null
          ? names.contains(t.name)
          : !onCommittedPhotos || storyPhotoNames.contains(t.name)))
        () {
          final file = File('${scanAnswersDirOf(language)}/${truth.name}.json');
          final json =
              jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
          final analysis = parseScan(json['raw']! as Map<String, Object?>,
              model: (json['answeredBy'] ?? json['model'])! as String,
              language: language);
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

/// The inputs (Decision 1): one stage set per photo, a stage set of three screens, the
/// whole library ("prompt only") and two photos without a stage set, with a character link.
/// Why the story evals skip on another photo folder (`KRITZEL_PHOTOS_DIR`): their inputs and
/// prompts name the committed made-up photos; a run on another set writes its own inputs.
final String? storyInputsSkip = onCommittedPhotos
    ? null
    : 'The story inputs and prompts name the committed made-up photos, not $photosDir';

/// One input per photo of any photo folder (plan effects-round-2, T3): a stage set of one screen
/// made from the photo's recorded scan answer, its live figures placed (the figures' tags and
/// light words as the app sends them; no figure named by the harness). Unlike [buildInputs] it
/// names no photo, so it runs on `KRITZEL_PHOTOS_DIR=<samples/real-set>` too.
List<StoryInput> folderInputs(List<InputPhoto> photos) => [
      for (final p in photos)
        StoryInput(
          id: p.name,
          kind: InputKind.stageSet,
          title: p.title,
          setting: p.setting,
          places: [
            InputPlace(id: 's1', photo: p, placed: [
              for (final f in p.figures)
                if (f.takenOut) f
            ]),
          ],
          figures: [
            for (final f in p.figures)
              if (f.takenOut) f
          ],
        ),
    ];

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
  // Three screens with few figures (the tanks' ten findings make the request too long).
  final pathPhotos = [
    photo('dog-on-a-rug-sideways'),
    photo('painted-elephant-with-balloons'),
    photo('knights-and-dragon-sideways'),
  ];
  final path = StoryInput(
    id: 'way-three-screens',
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
    photo('knights-and-dragon-sideways'),
    photo('boy-in-the-kitchen'),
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
        named('knights-and-dragon-sideways', 'kleiner Ritter'),
        named('boy-in-the-kitchen', 'das fröhliche Kind'),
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
  StoryPrompt('kitchen-cake', 'boy-in-the-kitchen', 'de',
      'Das Kind findet im Kühlschrank etwas Überraschendes. Lustig, mit einem kleinen Lied am Ende.',
      tests: [
        'plot',
        'mood'
      ],
      changes: [
        (at: 'first', request: 'Mach den Anfang spannender.'),
        (
          at: 'last',
          request: 'Das Lied soll kürzer sein, und die Katze tanzt dazu.'
        ),
      ]),
  StoryPrompt('kitchen-clock', 'boy-in-the-kitchen', 'de',
      'Die Uhr an der Wand wacht auf und erzählt dem Kind einen Witz.',
      tests: ['role change: a fixed figure speaks']),
  StoryPrompt('kitchen-goodnight', 'boy-in-the-kitchen', 'en',
      'A calm bedtime story: the child says goodnight to every thing in the kitchen.',
      tests: [
        'English story from German metadata',
        'mood'
      ],
      changes: [
        (at: 'first', request: 'The child should yawn and stretch first.'),
        (at: 'last', request: 'End with the lamp going dark.'),
      ]),
  StoryPrompt('tanks-party', 'sea-animals-in-tanks', 'de',
      'Die Meerestiere feiern ein Fest, aber der gelbe Streifenfisch kommt zu spät. Alle Tiere sollen etwas sagen.',
      tests: [
        'five actors (cast cap)',
        'plot'
      ],
      changes: [
        (at: 'first', request: 'Der Oktopus soll das Fest ankündigen.'),
        (at: 'last', request: 'Am Ende schwimmen alle vor Freude im Kreis.'),
      ]),
  StoryPrompt('tanks-lines', 'sea-animals-in-tanks', 'en',
      'The octopus says: "Who wants to play hide and seek?" Then the yellow striped fish says: "Me! I will count to three!" The others hide.',
      tests: ['exact lines', 'a German name in an English story']),
  StoryPrompt('dog-ball', 'dog-on-a-rug-sideways', 'de',
      'Der kleine Hund verliert seinen Ball und sucht ihn überall.',
      tests: [
        'plot',
        'movable props'
      ],
      changes: [
        (at: 'first', request: 'Der Ball soll wegrollen statt herunterfallen.'),
        (at: 'last', request: 'Der Hund bedankt sich beim Knochen.'),
      ]),
  StoryPrompt('dog-float', 'dog-on-a-rug-sideways', 'en',
      'The dog is sleepy; the ball and the bone float up into the sky one by one.',
      tests: ['vertical motion', 'mood']),
  StoryPrompt('knights-storm', 'knights-and-dragon-sideways', 'de',
      'Ein Picknick der Ritter auf der Wiese vor der Burg, dann zieht ein Gewitter auf, und danach kommt die Sonne wieder.',
      tests: [
        'weather and background change',
        'unnamed figures',
        'four actors'
      ],
      changes: [
        (at: 'first', request: 'Die Ritter sollen sich zuerst vorstellen.'),
        (at: 'last', request: 'Die Burg soll am Ende etwas sagen.'),
      ]),
  StoryPrompt('knights-dance', 'knights-and-dragon-sideways', 'en',
      'The dragon teaches the knights a dance.',
      tests: ['unnamed figures', 'movement']),
  StoryPrompt('elephant-night', 'painted-elephant-with-balloons', 'de',
      'Der Elefant schläft, der Wind weht die Luftballons weg, der Elefant wacht auf. Dann wird es Nacht.',
      tests: [
        'day to night',
        'wind effect'
      ],
      changes: [
        (at: 'first', request: 'Der Elefant soll im Schlaf schnarchen.'),
        (
          at: 'last',
          request: 'Die Luftballons kommen zurück und sagen gute Nacht.'
        ),
      ]),
  StoryPrompt('elephant-grass', 'painted-elephant-with-balloons', 'en',
      'The grass is grumpy and talks to the elephant.',
      tests: ['role change: a fixed figure speaks']),
  StoryPrompt('robots-star', 'pencil-robots-sideways', 'de',
      'Die Roboter suchen einen verlorenen Stern. Der Planet mit dem Ring gibt ihnen Tipps.',
      tests: [
        'role change: a fixed figure speaks',
        'four actors'
      ],
      changes: [
        (
          at: 'first',
          request: 'Der kleine Roboter-Hund soll den Stern zuerst vermissen.'
        ),
        (at: 'last', request: 'Alle verbeugen sich am Ende.'),
      ]),
  StoryPrompt('robots-party', 'pencil-robots-sideways', 'en',
      'A space party where the little robot dog wants to be heard.',
      tests: ['four actors', 'mood']),
  StoryPrompt('boats-race', 'boats-on-the-lake', 'de',
      'Das Segelboot und das Ruderboot machen ein Wettrennen bis zum Leuchtturm. Die Ente feuert sie an.',
      tests: ['movement on water', 'plot']),
  StoryPrompt('street-ride', 'street-with-cars-sideways', 'en',
      'The red car and the yellow bus drive through the town, and the child on the bike wants to race them.',
      tests: ['movement on a road', 'unnamed figures']),
  StoryPrompt('way-invite', 'way-three-screens', 'de',
      'Der Hund reist von seiner Wiese zum Elefanten und dann zu den Rittern, um alle zu seinem Fest einzuladen.',
      tests: [
        'several screens',
        'journey (scrolling)'
      ],
      changes: [
        (
          at: 'first',
          request: 'Der Hund soll sich vorher von seinem Ball verabschieden.'
        ),
        (at: 'last', request: 'Der Drache soll zuerst nicht aufwachen wollen.'),
      ]),
  StoryPrompt('way-lost', 'way-three-screens', 'en',
      'The dog gets lost and asks the elephant and the knights for the way home.',
      tests: ['several screens', 'a role across screens']),
  StoryPrompt('library-fish', 'library-prompt-only', 'de',
      'Eine Geschichte über den Fisch Flitzi, der von einem Ritter einen Zauberstern bekommt und sich in den grünen Drachen verwandelt.',
      tests: [
        'prompt only',
        'transformation (a role changes its figure)'
      ],
      changes: [
        (at: 'first', request: 'Flitzi soll traurig sein, weil er allein ist.'),
        (at: 'last', request: 'Die Verwandlung soll mit Glitzern passieren.'),
      ]),
  StoryPrompt('library-winter', 'library-prompt-only', 'en',
      'Make a story about friendship in winter.',
      tests: ['prompt only', 'a setting no background has (winter)']),
  StoryPrompt('scan-home', 'photos-without-stage-set', 'de',
      'Der kleine Ritter kommt von der Burg nach Hause in die Küche und erzählt, was er erlebt hat.',
      tests: [
        'photos without a stage set',
        'same being across photos'
      ],
      changes: [
        (
          at: 'first',
          request: 'Vor der Burg soll er sich von den anderen verabschieden.'
        ),
        (at: 'last', request: 'In der Küche soll er den Kuchen finden.'),
      ]),
  StoryPrompt('scan-dream', 'photos-without-stage-set', 'en',
      'The child dreams of being a knight on the hill with the dragon.',
      tests: ['photos without a stage set', 'same being across photos']),
];

/// The audience check's prompts (plan audience-setting, Decision 7): a dragon, a lost cat and a
/// ghost ship, each written for every audience (`KRITZEL_STORY_AUDIENCE_PROMPTS=1`, the audience
/// from `KRITZEL_EVAL_AUDIENCE`). Synthetic, written for the check; no child wrote them.
const audiencePrompts = [
  StoryPrompt('audience-dragon', 'knights-and-dragon-sideways', 'en',
      'The dragon wakes up angry and the knights have to face it.',
      tests: ['audience: conflict and danger']),
  StoryPrompt('audience-lost-cat', 'boy-in-the-kitchen', 'de',
      'Die Katze ist verschwunden, und das Kind sucht sie die ganze Nacht.',
      tests: ['audience: worry and loss']),
  StoryPrompt('audience-ghost-ship', 'boats-on-the-lake', 'en',
      'A ghost ship appears on the lake at night.',
      tests: ['audience: something spooky']),
];
