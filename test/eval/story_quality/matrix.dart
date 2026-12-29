// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_response.dart';

import '../../features/stories/playwright/craft_deck_fixture.dart';
import '../story_inputs.dart';

// The story-quality harness (plan quality-harness, T4): what is written, and from which
// drawings. `matrix.json` holds the 60 cells and the 24-cell subset of round 1; a cell on a
// drawing is one [CellJob] (language, tone, genre, idea, prompt, own lines, audience). The
// drawings are set M (made-up, committed) and set R (three real pictures as text only, read
// from scan records that stay on the owner's machine).

const matrixFile = 'test/eval/story_quality/matrix.json';

/// What a cell varies.
enum CellKind { tone, genre, pair, idea, prompt, ownLines, audience }

/// One cell of the matrix.
final class MatrixCell {
  MatrixCell._(this.index, Map<String, Object?> json)
      : id = json['id']! as String,
        kind = CellKind.values.byName(json['kind']! as String),
        tone = json['tone'] as String?,
        genre = json['genre'] as String?,
        ideaSlot = json['ideaSlot'] as int?,
        prompt = (json['prompt'] as Map?)?.cast<String, String>(),
        ownLines = {
          for (final MapEntry(:key, :value)
              in (json['ownLines'] as Map? ?? const {}).entries)
            key as String: [...value as List].cast<String>(),
        },
        audience = json['audience'] as String? ?? 'child',
        needs = {...(json['needs'] as List? ?? const []).cast<String>()},
        avoid = {...(json['avoid'] as List? ?? const []).cast<String>()};

  /// Its place in the matrix (0 … 59): the languages alternate by it.
  final int index;
  final String id;
  final CellKind kind;
  final String? tone, genre;

  /// For an idea cell, its slot (0 … 11): which idea it takes depends on the drawing.
  final int? ideaSlot;

  /// A prompt-only cell's prompt, by language.
  final Map<String, String>? prompt;

  /// An own-lines cell's lines, by language.
  final Map<String, List<String>> ownLines;

  /// `child`, `teen` or `adult`.
  final String audience;

  /// What the drawing must carry for this cell ([twoSpeakers]); plan eval-inputs.
  final Set<String> needs;

  /// The drawings this cell does not run on, by name (a wish for a cake on a drawing whose
  /// obvious story is the cake).
  final Set<String> avoid;
}

/// A cell's need: its drawing has two or more figures that may speak (own lines for two
/// voices, "One of them has a secret", an idea for two).
const twoSpeakers = 'twoSpeakers';

/// `{1}`, `{2}` at the head of an own line: the drawing's first and second figure that may
/// speak.
final _speakerSlot = RegExp(r'^\{(\d)\}:\s*');

/// One story to write: a cell on a drawing.
final class CellJob {
  CellJob({
    required this.cell,
    required this.drawing,
    required this.language,
    this.tone,
    this.genre,
    this.idea,
    this.prompt = '',
    this.ownLines = const [],
    required this.audience,
    this.ordered,
  });

  final MatrixCell cell;

  /// The drawing's place in the run's list.
  final int drawing;
  final String language;
  final String? tone, genre, idea;

  /// The family's prompt; empty for every cell but a prompt-only one.
  final String prompt;
  final List<String> ownLines;
  final String audience;

  /// What was ordered, as a judge may read it (`Tone: Funny. Kind of story: Fable with a
  /// lesson.`); null when no tone or genre was.
  final String? ordered;
}

/// The matrix as committed.
final class Matrix {
  Matrix._(this.tones, this.genres, this.ideas, this.cells, this.round1,
      this.notInAppYet, this.setM, this.setMDefault,
      {required this.added,
      required this.setMHard,
      required this.setMBefore,
      required this.ideaNeeds,
      required this.ideaAvoid,
      required this.ideaOnly});

  factory Matrix.load() {
    final json =
        jsonDecode(File(matrixFile).readAsStringSync()) as Map<String, Object?>;
    List<String> strings(String key) => [...json[key]! as List].cast<String>();
    final cells = [
      for (final (i, cell) in (json['cells']! as List).indexed)
        MatrixCell._(i, (cell as Map).cast<String, Object?>()),
    ];
    final byId = {for (final cell in cells) cell.id: cell};
    Map<String, Set<String>> sets(String key) => {
          for (final MapEntry(key: id, :value)
              in (json[key] as Map? ?? const {}).entries)
            id as String: {...(value as List).cast<String>()},
        };
    return Matrix._(
        strings('tones'),
        strings('genres'),
        strings('ideas'),
        cells,
        [for (final id in strings('round1')) byId[id]!],
        strings('notInAppYet').toSet(),
        strings('setM'),
        strings('setMDefault'),
        added: [
          for (final (i, cell) in (json['added'] as List? ?? const []).indexed)
            MatrixCell._(
                cells.length + i, (cell as Map).cast<String, Object?>()),
        ],
        setMHard: strings('setMHard'),
        setMBefore: strings('setMBefore'),
        ideaNeeds: sets('ideaNeeds'),
        ideaAvoid: sets('ideaAvoid'),
        ideaOnly: sets('ideaOnly'));
  }

  final List<String> tones, genres, ideas;
  final List<MatrixCell> cells;

  /// The 24 cells the other writers run in round 1.
  final List<MatrixCell> round1;

  /// Ids a cell may name before the app has them (`sarcastic`, plan 7 of the batch).
  final Set<String> notInAppYet;

  /// The made-up drawings with a recorded scan answer, and the ones a run takes by default:
  /// the standard drawings, each with two or more figures that may speak in both languages'
  /// scan answers (plan eval-inputs).
  final List<String> setM, setMDefault;

  /// Cells added after the rounds, outside the 60 (the rounds' counts and the cells' places
  /// stay): reached by id through [cell].
  final List<MatrixCell> added;

  /// The named hard cases: run and reported apart, never mixed into a standard run.
  final List<String> setMHard;

  /// The four drawings the rounds before plan eval-inputs ran on (two of them the hard
  /// cases): kept so those rounds' builders and records read as they ran.
  final List<String> setMBefore;

  /// What an idea needs of its drawing, the drawings it avoids, and the only drawings it runs
  /// on, by idea id.
  final Map<String, Set<String>> ideaNeeds, ideaAvoid, ideaOnly;

  /// The cell [id], of the 60 or of [added].
  MatrixCell cell(String id) =>
      [...cells, ...added].firstWhere((c) => c.id == id);

  /// Why [job] cannot play on the drawing [name] with [speakers] figures that may speak; null
  /// when it can.
  String? misfit(CellJob job, String name, int speakers) {
    final idea = job.idea;
    final needs = {...job.cell.needs, ...?ideaNeeds[idea]};
    if (needs.contains(twoSpeakers) && speakers < 2) {
      return '${job.cell.id} needs two figures that may speak; $name has '
          '$speakers';
    }
    if (job.cell.avoid.contains(name) ||
        (ideaAvoid[idea]?.contains(name) ?? false)) {
      return '${job.cell.id}${idea == null ? '' : ' ($idea)'} avoids $name';
    }
    if (ideaOnly[idea] case final only? when !only.contains(name)) {
      return '${job.cell.id} ($idea) runs only on ${only.join(', ')}';
    }
    return null;
  }

  /// The language of [cell] on drawing [drawing]: the cells alternate, the drawings swap.
  String languageOf(MatrixCell cell, int drawing) =>
      (cell.index + drawing).isEven ? 'de' : 'en';

  /// The idea an idea cell of [slot] takes on drawing [drawing]: twelve slots step through
  /// the ideas, each drawing twelve further on, so three drawings cover all of them.
  String ideaOf(int slot, int drawing) =>
      ideas[(slot + 12 * drawing) % ideas.length];

  /// [cell] on drawing [drawing] as a story to write, in the language the matrix gives it.
  CellJob jobOf(MatrixCell cell, int drawing) =>
      jobIn(cell, drawing, languageOf(cell, drawing));

  /// [cell] on drawing [drawing] as a story to write in [language] (round 1 chooses the
  /// language apart from the drawing).
  ///
  /// [speakers] are the drawing's figures that may speak, by the names the request gives
  /// them: an own line's `{1}` and `{2}` become the first and the second. Without them the
  /// lines go out with no speaker, as the rounds before plan eval-inputs sent them (the
  /// narrator's by the app's rule, which made every own-lines result of those rounds a test
  /// of the input, not of the writer); only their builders call it so.
  CellJob jobIn(MatrixCell cell, int drawing, String language,
      {List<String>? speakers}) {
    String line(String text) {
      final slot = _speakerSlot.firstMatch(text);
      if (slot == null) return text;
      final rest = text.substring(slot.end);
      if (speakers == null) return rest;
      final n = int.parse(slot[1]!);
      if (n > speakers.length) {
        throw StateError('${cell.id}: the line "$rest" is for speaker $n, and '
            'the drawing has ${speakers.length} that may speak');
      }
      return '${speakers[n - 1]}: $rest';
    }

    return CellJob(
      cell: cell,
      drawing: drawing,
      language: language,
      tone: cell.tone,
      genre: cell.genre,
      idea: cell.ideaSlot == null ? null : ideaOf(cell.ideaSlot!, drawing),
      prompt: cell.prompt?[language] ?? '',
      ownLines: [
        for (final l in cell.ownLines[language] ?? const <String>[]) line(l)
      ],
      audience: cell.audience,
      ordered: orderedOf(tone: cell.tone, genre: cell.genre),
    );
  }

  /// Every job of [cells] (default: all 60) on [drawings] drawings, cell by cell.
  List<CellJob> jobs(int drawings, {List<MatrixCell>? cells}) => [
        for (final cell in cells ?? this.cells)
          for (var k = 0; k < drawings; k++) jobOf(cell, k),
      ];
}

String _label(String id) {
  for (final card in [...shippedCraftDeck.tones, ...shippedCraftDeck.genres]) {
    if (card.id == id) return card.label('en');
  }
  // An id the app doesn't have yet: its own word, capitalised.
  return '${id[0].toUpperCase()}${id.substring(1)}';
}

/// The family's choices as a judge may read them, for the criterion "fit to tone and genre".
String? orderedOf({String? tone, String? genre}) {
  final parts = [
    if (tone != null) 'Tone: ${_label(tone)}.',
    if (genre != null) 'Kind of story: ${_label(genre)}.',
  ];
  return parts.isEmpty ? null : parts.join(' ');
}

/// The app's ids, for the matrix's test.
Set<String> appToneIds() => {for (final t in shippedCraftDeck.tones) t.id};
Set<String> appGenreIds() => {for (final g in shippedCraftDeck.genres) g.id};
Set<String> appIdeaIds() => {for (final s in shippedCraftDeck.ideas) s.id};

/// Set M: one input per made-up drawing of [names] (a stage set of one screen from the
/// photo's recorded scan answer), in [names]' order.
///
/// The scan answers are the ones recorded in [language]: a run that writes in both languages
/// builds both sets and gives each story the one in its language (plan eval-inputs; the rounds
/// before it read the German answers for every story).
List<StoryInput> setMInputs(List<String> names, {String language = 'de'}) {
  final inputs = {
    for (final input in folderInputs(
        loadInputPhotos(names: names.toSet(), language: language)))
      input.id: input,
  };
  return [for (final name in names) inputs[name]!];
}

// --- Set R: real pictures, as text only -------------------------------------------------------

/// The folder of the real pictures' scan records (one model's `*.json` records, each with the
/// scan's `raw` answer). On the owner's machine: `samples/eval-records/ai-scan/<model>/` of his
/// checkout, git-ignored. Unset: set R is skipped.
const realScanRecordsVar = 'KRITZEL_REAL_SCAN_RECORDS';

/// Where everything made from set R goes (requests, stories, judge answers): outside the
/// repository. Only numbers are committed.
const realSetOut = '../kritzel-theater-evaldata/story-quality/real';

/// The sheet a real picture is assumed to be (a lying A4 page): set R sends no image, so only
/// the figures' places on the stage need a size.
const _assumedSheet = (width: 1414, height: 1000);

/// A real picture of set R: its scan answer under a neutral name. The picture's own name stays
/// on the owner's machine: it is in no id, request or result the harness writes.
final class RealPicture {
  RealPicture(this.name, this.rule, this.photo);

  /// `real-1`, `real-2`, `real-3`.
  final String name;

  /// Why it was chosen: `few figures`, `many figures` or `a place with things`.
  final String rule;
  final InputPhoto photo;

  int get figures => photo.figures.length;
  int get live => photo.figures.where((f) => f.takenOut).length;
}

/// What the reader found in the records folder.
final class RealSet {
  RealSet(this.records, this.pictures, {this.withoutPlayers = 0});

  /// The records with a scan answer in the folder.
  final int records;

  /// Of those, the records left out of the choice: no figure that can play (nobody to cast).
  final int withoutPlayers;

  /// The three chosen (fewer if the folder has fewer records).
  final List<RealPicture> pictures;

  List<StoryInput> get inputs =>
      folderInputs([for (final picture in pictures) picture.photo]);
}

/// Set R from [folder] (default: the environment's [realScanRecordsVar]); null when no folder
/// is given. Three pictures are chosen by rule, not by name, for variety: the one with the
/// fewest figures, of the rest the one with the most figures that can play (taken out of the
/// picture), and of the rest the one with the most things painted into the place. Ties go to
/// the first in file-name order. A record without a figure that can play is never chosen.
RealSet? loadRealSet({String? folder}) {
  final path = folder ?? Platform.environment[realScanRecordsVar];
  if (path == null || path.isEmpty) return null;
  final dir = Directory(path);
  if (!dir.existsSync()) {
    throw StateError('$realScanRecordsVar: no such folder');
  }
  final files = dir
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  final photos = <InputPhoto>[];
  for (final file in files) {
    final json = jsonDecode(file.readAsStringSync());
    if (json is! Map || json['raw'] is! Map) continue;
    final analysis = parseScan((json['raw'] as Map).cast<String, Object?>(),
        model: (json['answeredBy'] ?? json['model'] ?? '') as String,
        language: 'de');
    // The name is replaced once the three are chosen.
    photos.add(InputPhoto('record-${photos.length}', analysis,
        _assumedSheet.width, _assumedSheet.height));
  }
  int live(InputPhoto p) => p.figures.where((f) => f.takenOut).length;
  final rest = [
    for (final photo in photos)
      if (live(photo) > 0) photo,
  ];
  final withoutPlayers = photos.length - rest.length;
  InputPhoto? take(int Function(InputPhoto) score) {
    if (rest.isEmpty) return null;
    var best = rest.first;
    for (final photo in rest.skip(1)) {
      if (score(photo) > score(best)) best = photo;
    }
    rest.remove(best);
    return best;
  }

  final chosen = [
    (rule: 'few figures', photo: take((p) => -p.figures.length)),
    (rule: 'many figures', photo: take(live)),
    (
      rule: 'a place with things',
      photo: take((p) => p.figures.length - live(p))
    ),
  ];
  return RealSet(
      photos.length,
      [
        for (final (i, pick) in chosen.indexed)
          if (pick.photo case final photo?)
            RealPicture(
                'real-${i + 1}',
                pick.rule,
                InputPhoto('real-${i + 1}', photo.analysis, photo.width,
                    photo.height)),
      ],
      withoutPlayers: withoutPlayers);
}
