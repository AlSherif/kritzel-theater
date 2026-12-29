// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/playwright/playwright_model.dart'
    show CommissionFigure, PlayLength;
import 'package:kritzel_theater/features/stories/stories.dart' show StageRole;
import 'package:kritzel_theater/features/stories/writing/domain/play_commission_source.dart'
    show commissionOf, speakerNames;
import 'package:kritzel_theater/features/stories/writing/writing.dart'
    show StoryRequestReady;

import '../../features/stories/playwright/craft_deck_fixture.dart'
    show shippedCraftDeck;
import '../story_eval.dart' show WriterPrompt, requestOf;
import '../story_inputs.dart' show StoryInput;
import 'matrix.dart';
import 'pipeline/arms.dart' show typedTones;
import 'pipeline_check.dart' show CheckJob;

// Clean test inputs (plan eval-inputs, after the input check of 2026-12-29). A story test built
// here gets: the scan answer in the story's language; every drawing in both languages and every
// audience in both languages; cells only on drawings that can carry them; own lines whose
// speakers are figures of that drawing that may speak. And it can say, for a judge and for the
// page, what was ordered: the audience, the wish, the idea, the own lines, the picture and who
// may speak.

/// The languages a run writes in.
const cleanLanguages = ['de', 'en'];

/// Whether the app lets [figure] speak: what the playwright's sheet says of it.
bool maySpeak(CommissionFigure figure) => figure.makesSounds;

/// One figure of a drawing as the writer is told of it.
typedef CastFigure = ({
  String name,
  String? kind,
  StageRole role,

  /// The app's sheet lets it speak.
  bool speaks,

  /// It is marked as making sounds.
  bool sounds,
});

/// A drawing's cast in one language, read from the request the app would send.
final class DrawingCast {
  DrawingCast(this.drawing, this.language, this.title, this.setting,
      List<CastFigure> figures)
      : figures = List.unmodifiable(figures);

  final String drawing, language;
  final String? title, setting;
  final List<CastFigure> figures;

  List<CastFigure> get actors => [
        for (final f in figures)
          if (f.role == StageRole.actor) f
      ];

  /// The actors the sheet lets speak, by name, in the drawing's order: an own line's `{1}`
  /// and `{2}`.
  List<String> get speakers => [
        for (final f in actors)
          if (f.speaks) f.name
      ];

  /// The actors the sheet keeps silent.
  List<String> get silentActors => [
        for (final f in actors)
          if (!f.speaks) f.name
      ];

  /// Things (no actors) the sheet lets speak.
  List<String> get speakingThings => [
        for (final f in figures)
          if (f.role != StageRole.actor && f.speaks) f.name,
      ];

  /// Things marked as making sounds.
  List<String> get soundingThings => [
        for (final f in figures)
          if (f.role != StageRole.actor && f.sounds) f.name,
      ];

  /// The picture as a judge is told it: the title, the setting, the figures by name and
  /// kind, and who may speak.
  String get described {
    String named(CastFigure f) =>
        f.kind == null || f.kind!.isEmpty ? f.name : '${f.name} (${f.kind})';
    final things = [
      for (final f in figures)
        if (f.role != StageRole.actor) named(f),
    ];
    return [
      '"${title ?? 'a drawing'}"${setting == null || setting!.isEmpty ? '' : ', $setting'}.',
      'Its characters: ${actors.isEmpty ? 'none' : actors.map(named).join('; ')}.',
      if (things.isNotEmpty) 'Things in it: ${things.join('; ')}.',
      'The writer was told these may speak: '
          '${[
        ...speakers,
        ...speakingThings
      ].isEmpty ? 'nobody but the narrator' : [
              ...speakers,
              ...speakingThings
            ].join('; ')}.',
      if (silentActors.isNotEmpty)
        'The writer was told these act and never speak: '
            '${silentActors.join('; ')}.',
    ].join(' ');
  }
}

/// The cast of [input] in [language], from the request and the commission the app builds.
DrawingCast castOf(StoryInput input, String language) {
  final build = requestOf(input, WriterPrompt('cast', input.id, language, ''));
  final request = (build as StoryRequestReady).request;
  final names = speakerNames(request);
  final commission = commissionOf(request, audience: 'child');
  final sheet = {for (final f in commission.figures) f.name: f};
  return DrawingCast(input.id, language, input.title, input.setting, [
    for (final figure in request.figures)
      if (figure.facts case final facts?)
        (
          name: names[figure.alias]!,
          kind: facts.what,
          role: facts.role,
          speaks: maySpeak(sheet[names[figure.alias]]!),
          sounds: facts.makesSounds,
        ),
  ]);
}

/// Set M in both languages: each drawing's input and cast from the scan answer recorded in
/// that language.
final class CleanInputs {
  CleanInputs._(this.names, this._inputs, this._casts);

  factory CleanInputs.load(List<String> names) {
    final inputs = {
      for (final language in cleanLanguages)
        language: {
          for (final input in setMInputs(names, language: language))
            input.id: input,
        },
    };
    return CleanInputs._(List.unmodifiable(names), inputs, {
      for (final language in cleanLanguages)
        language: {
          for (final input in inputs[language]!.values)
            input.id: castOf(input, language),
        },
    });
  }

  final List<String> names;
  final Map<String, Map<String, StoryInput>> _inputs;
  final Map<String, Map<String, DrawingCast>> _casts;

  StoryInput input(String drawing, String language) =>
      _inputs[language]![drawing]!;

  DrawingCast cast(String drawing, String language) =>
      _casts[language]![drawing]!;

  StoryInput inputOf(CheckJob job) => input(job.input, job.language);

  DrawingCast castOfJob(CheckJob job) => cast(job.input, job.language);

  /// The fewest figures that may speak [drawing] has in either language.
  int speakers(String drawing) => cleanLanguages
      .map((l) => cast(drawing, l).speakers.length)
      .reduce((a, b) => a < b ? a : b);

  /// The cast table of the page: per drawing and language the actors, who may speak, the
  /// silent actors, the things that speak or sound, and the names.
  String castTable() {
    final out = StringBuffer()
      ..writeln('| Drawing | Language | Actors | May speak | Silent actors | '
          'Things that speak | Names |')
      ..writeln('| --- | --- | ---: | ---: | --- | --- | --- |');
    for (final name in names) {
      for (final language in cleanLanguages) {
        final c = cast(name, language);
        out.writeln('| `$name` | $language | ${c.actors.length} | '
            '${c.speakers.length} | '
            '${c.silentActors.isEmpty ? 'none' : c.silentActors.join(', ')} | '
            '${c.speakingThings.isEmpty ? 'none' : c.speakingThings.join(', ')} | '
            '${c.actors.map((f) => f.name).join(', ')} |');
      }
    }
    return out.toString();
  }
}

/// A job could not be placed on any drawing.
final class NoDrawingFits extends StateError {
  NoDrawingFits(super.message);
}

/// The jobs of [cells] (per audience: the matrix cell and whether at full length) on
/// [drawings], crossed: story i is German when `i + i ~/ n` is even (n drawings), so the
/// language changes from story to story and swaps with every pass over the drawings; it plays
/// on drawing i mod n when the cell fits there ([Matrix.misfit]) and that drawing still has
/// room in that language, else on the next that does. No drawing fits: [NoDrawingFits].
///
/// With [fixed], a cell is written on each of these drawings in each language instead (the
/// own-lines run: every cell on the same drawings in both languages).
List<CheckJob> cleanJobs(
  Matrix matrix,
  CleanInputs inputs, {
  required Map<String, List<(String cell, bool full)>> cells,
  required List<String> drawings,
  bool fixed = false,
}) {
  final tones = {for (final card in shippedCraftDeck.tones) card.id};
  final total = cells.values.fold<int>(0, (n, c) => n + c.length);
  final n = drawings.length;
  // How many stories a drawing may take in one language.
  final room = (total / (n * cleanLanguages.length)).ceil();
  final taken = <(String, String), int>{};
  final jobs = <CheckJob>[];

  CheckJob make(String audience, String id, bool full, String drawing,
      String language, String jobId) {
    final cell = matrix.cell(id);
    final cast = inputs.cast(drawing, language);
    final job = matrix.jobIn(cell, 0, language, speakers: cast.speakers);
    final known = job.tone == null || tones.contains(job.tone);
    return CheckJob(
      id: jobId,
      cell: id,
      input: drawing,
      language: language,
      audience: audience,
      length: full ? PlayLength.full : null,
      tone: known ? job.tone : null,
      genre: job.genre,
      idea: job.idea,
      prompt: job.prompt.isNotEmpty
          ? job.prompt
          : (known ? '' : typedTones[job.tone]?[language] ?? ''),
      ownLines: job.ownLines,
    );
  }

  String? misfit(String id, String drawing) {
    final cell = matrix.cell(id);
    // The idea and the needs do not depend on the language.
    return matrix.misfit(
        matrix.jobIn(cell, 0, 'en', speakers: const ['A', 'B']),
        drawing,
        inputs.speakers(drawing));
  }

  var i = 0;
  for (final MapEntry(key: audience, value: list) in cells.entries) {
    for (final (id, full) in list) {
      if (fixed) {
        for (final drawing in drawings) {
          if (misfit(id, drawing) case final why?) throw NoDrawingFits(why);
          for (final language in cleanLanguages) {
            jobs.add(make(audience, id, full, drawing, language,
                '$audience-$id-$drawing-$language'));
          }
        }
        continue;
      }
      final language = (i + i ~/ n).isEven ? 'de' : 'en';
      final order = [for (var k = 0; k < n; k++) drawings[(i + k) % n]];
      final fits = [
        for (final d in order)
          if (misfit(id, d) == null) d,
      ];
      if (fits.isEmpty) {
        throw NoDrawingFits(order.map((d) => misfit(id, d)).toSet().join('; '));
      }
      final drawing = fits.firstWhere((d) => (taken[(d, language)] ?? 0) < room,
          orElse: () => fits.first);
      taken.update((drawing, language), (c) => c + 1, ifAbsent: () => 1);
      jobs.add(make(audience, id, full, drawing, language, '$audience-$id'));
      i++;
    }
  }
  return jobs;
}

/// How [jobs] cross drawing, language and audience: the counts, for the page and the test.
final class Crossing {
  Crossing(Iterable<CheckJob> jobs) : jobs = List.unmodifiable(jobs);

  final List<CheckJob> jobs;

  int count({String? drawing, String? language, String? audience}) => jobs
      .where((j) =>
          (drawing == null || j.input == drawing) &&
          (language == null || j.language == language) &&
          (audience == null || j.audience == audience))
      .length;

  Set<String> get drawings => {for (final j in jobs) j.input};
  Set<String> get audiences => {for (final j in jobs) j.audience};

  /// What is tied or lopsided, as sentences; empty when the jobs are crossed: every drawing
  /// and every audience in both languages, the two languages of each within [slack] of each
  /// other, and no drawing with more than [mostShare] of the stories when there are five or
  /// more drawings.
  List<String> problems({int slack = 1, double mostShare = 0.2}) {
    final out = <String>[];
    for (final d in drawings) {
      final de = count(drawing: d, language: 'de'),
          en = count(drawing: d, language: 'en');
      if (de == 0 || en == 0) out.add('$d is written in one language only');
      if ((de - en).abs() > slack) out.add('$d: $de German, $en English');
      if (drawings.length >= 5 &&
          count(drawing: d) > (jobs.length * mostShare).ceil()) {
        out.add('$d has ${count(drawing: d)} of ${jobs.length} stories');
      }
    }
    for (final a in audiences) {
      final de = count(audience: a, language: 'de'),
          en = count(audience: a, language: 'en');
      if (de == 0 || en == 0) out.add('$a is written in one language only');
      if ((de - en).abs() > slack + 1) out.add('$a: $de German, $en English');
    }
    return out;
  }

  /// The table of drawing × language (and the audiences beside it) as Markdown.
  String table() {
    final as = audiences.toList();
    final out = StringBuffer()
      ..writeln('| Drawing | German | English | ${as.join(' | ')} |')
      ..writeln('| --- | ---: | ---: | ${as.map((_) => '---:').join(' | ')} |');
    for (final d in drawings) {
      out.writeln('| `$d` | ${count(drawing: d, language: 'de')} | '
          '${count(drawing: d, language: 'en')} | '
          '${as.map((a) => count(drawing: d, audience: a)).join(' | ')} |');
    }
    out.writeln('| all | ${count(language: 'de')} | ${count(language: 'en')} | '
        '${as.map((a) => '${count(audience: a, language: 'de')} de, '
            '${count(audience: a, language: 'en')} en').join(' | ')} |');
    return out.toString();
  }
}

/// The audiences as a judge is told them.
const audienceWords = {
  'little': 'a very young child (about two to five) on a lap',
  'child': 'a child and the grown-up beside them',
  'teen': 'older children and teenagers',
  'adult': 'grown-ups',
};

String _label(String id) {
  for (final card in [
    ...shippedCraftDeck.tones,
    ...shippedCraftDeck.genres,
    ...shippedCraftDeck.ideas,
  ]) {
    if (card.id == id) return card.label('en');
  }
  return id;
}

/// What was ordered for [job], as every judge is told it (the screen, the panel, the critic,
/// the owner's page): who it is for, what the family asked, its own lines with their
/// speakers, the picture and who may speak. Never the writer, the arm or the cards.
String orderOf(CheckJob job, DrawingCast cast) => [
      'Written for: ${audienceWords[job.audience] ?? job.audience}.',
      'Language: ${job.language == 'de' ? 'German' : 'English'}.',
      'Length asked: ${job.full ? 'full (two to three minutes)' : 'short (about a minute)'}.',
      if (job.prompt.isNotEmpty)
        'The family typed this wish: "${job.prompt}"'
      else if (job.idea != null)
        'The family picked this story idea: ${_label(job.idea!)}.'
      else if (job.ownLines.isEmpty)
        'The family typed no wish and picked no idea.',
      if (job.tone != null) 'Tone picked: ${_label(job.tone!)}.',
      if (job.genre != null) 'Kind of story picked: ${_label(job.genre!)}.',
      if (job.ownLines.isNotEmpty)
        'The family wrote these lines, which had to be kept word for word, '
            'said by this speaker: ${job.ownLines.map((l) => '"$l"').join(' / ')}',
      'The picture: ${cast.described}',
    ].join('\n');
