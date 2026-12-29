// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show AiModelSlot;
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart'
    show decodeStory;
import 'package:kritzel_theater/features/stories/playwright/data/prompts/play_prompts.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright_model.dart'
    show CastPart, CraftDeck;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/domain/own_lines.dart';
import 'package:kritzel_theater/features/stories/writing/domain/play_commission_source.dart'
    show commissionOf, speakerNames;
import 'package:kritzel_theater/features/stories/writing/writing.dart'
    show StoryRequestReady;

import '../../features/stories/playwright/craft_deck_fixture.dart'
    show shippedCraftDeck;
import '../ai_scan_eval.dart' show RecordingClient;
import '../language_check_measure.dart' show bundledWordLists;
import '../story_eval.dart' show WriterPrompt, requestOf;
import '../story_inputs.dart' show storyInputsSkip;
import 'cards/deepseek_play_cards.dart';
import 'clean_inputs.dart';
import 'deck_check.dart' show criticQuestions;
import 'deepseek_check_test.dart' show withWriter;
import 'deepseek_second_test.dart' show deepSeek, moreCells;
import 'judges.dart';
import 'ledger.dart';
import 'matrix.dart';
import 'pairs_page.dart';
import 'pipeline_check.dart';
import 'signals.dart';
import 'story_text.dart';

/// The runs of plan eval-inputs (the input check of 2026-12-29; the owner 2026-12-29: "Yes go
/// ahead", up to 1.60 USD; costs money, run with the owner's eval key):
///
///     KRITZEL_EVAL_OPENROUTER_KEY=… KRITZEL_INPUTS_RUN=<run> \
///         flutter test test/eval/story_quality/eval_inputs_test.dart
///
/// Every run writes through the app's own pipeline (`pipeline_check.dart`) on clean inputs
/// (`clean_inputs.dart`): the scan answer in the story's language, every drawing in both
/// languages, cells only where they fit, own lines with their speakers. The runs ([runs]):
///
/// - `silent-before`, `silent-after`: the same 16 jobs with the app before and after the
///   "silent" fix (the run is named for the code it was run on; nothing here switches it);
/// - `writers-G`, `writers-A`: the second DeepSeek test's 24 cells, six for each audience, on
///   the six standard drawings, by the shipped writer and by DeepSeek V4 Pro with the cards
///   fitted to it, two samples each;
/// - `lines`: five own-lines cells on two drawings, each drawing in both languages, two samples;
/// - `little`: round 1b's seven kinds of cells for the little ones, each in both languages
///   (the children's, teens' and grown-ups' plays they are held against are the writers'
///   run's).
///
/// Everything written goes to `build/eval/story-quality/eval-inputs/<run>/s<k>/`; each run
/// appends its row to the ledger under `eval-inputs`.
///
/// - `KRITZEL_INPUTS_SAMPLES`: how often each cell is written (the run's own number).
/// - `KRITZEL_PIPELINE_CHECK_JOBS`: only these stories, by id.
/// - `KRITZEL_INPUTS_CAP`: this run's own cap in USD, below what the plan has left.
/// - `KRITZEL_INPUTS_LANES`: how many stories are written at a time (4).
///
/// By hand, 0 USD (everything stays below build/ or goes where the caller says):
///
/// - `INPUTS_PRINT=<run>`: the input check before the run: the crossing table, the casts and
///   one whole playwright request per drawing and kind of cell, into
///   `<out>/<run>/inputs.md`, to be read before anything is sent;
/// - `INPUTS_COUNTS=<run>[,<run>]`: the counts per drawing after a run;
/// - `INPUTS_CRITIC=<run>,<run>`: the blind critic's selection for two runs, pair by pair
///   (`INPUTS_CRITIC_AUDIENCE`: one audience's stories only);
/// - `INPUTS_OWNER=<dir>`: the owner's pairs page for `writers-A` against `writers-G`.
const plan = 'eval-inputs';
const _out = 'build/eval/story-quality/eval-inputs';

/// The drawings of the "silent" measurement: the sea animals (no actor marked as making
/// sounds), the night camp (a campfire that "speaks"), the street and the kite (silent actors
/// beside things that "speak").
const silentDrawings = [
  'sea-animals-in-tanks',
  'night-camp-with-moon',
  'street-with-cars-sideways',
  'kite-over-the-meadow',
];

/// Its cells: one for each kind of order, none that names who speaks.
const silentCells = [
  (audience: 'little', cell: 'tone-funny'),
  (audience: 'child', cell: 'prompt-01'),
  (audience: 'child', cell: 'genre-detective'),
  (audience: 'teen', cell: 'audience-sarcastic-teen'),
];

/// The own-lines run's drawings: four figures that may speak, and exactly two.
const linesDrawings = ['knights-and-dragon-sideways', 'boy-in-the-kitchen'];

/// The little ones' cells (round 1b's seven kinds: three tones, three forms, an idea).
const littleCells = [
  (id: 'funny', tone: 'funny', genre: null, idea: null),
  (id: 'slapstick', tone: null, genre: 'slapstick', idea: null),
  (id: 'calm', tone: 'calm', genre: null, idea: null),
  (id: 'rhyme', tone: null, genre: 'rhyme', idea: null),
  (id: 'sarcastic', tone: 'sarcastic', genre: null, idea: null),
  (id: 'hideAndSeek', tone: null, genre: null, idea: 'hideAndSeek'),
  (id: 'narrated', tone: null, genre: 'narrated', idea: null),
];

/// One run: its jobs, how often each is written, and who writes.
typedef InputsRun = ({
  List<CheckJob> jobs,
  int samples,
  bool deepSeek,
  String about,
});

/// The 24 cells of the writers' run: plan writer-pipeline's 16 and the second DeepSeek
/// test's eight, six for each audience.
Map<String, List<(String, bool)>> writersCells() => {
      for (final MapEntry(key: audience, value: cells)
          in pipelineCheckCells.entries)
        audience: [...cells, ...moreCells[audience]!],
    };

/// The "silent" measurement's 16 jobs: every cell on every drawing, German when the cell's
/// and the drawing's places add up even, so each cell and each drawing has two stories in
/// each language.
List<CheckJob> silentJobs(Matrix matrix, CleanInputs inputs) => [
      for (final (c, cell) in silentCells.indexed)
        for (final (d, drawing) in silentDrawings.indexed)
          () {
            final language = (c + d).isEven ? 'de' : 'en';
            final job = matrix.jobIn(matrix.cell(cell.cell), 0, language,
                speakers: inputs.cast(drawing, language).speakers);
            return CheckJob(
              id: '${cell.audience}-${cell.cell}-$drawing',
              cell: cell.cell,
              input: drawing,
              language: language,
              audience: cell.audience,
              tone: job.tone,
              genre: job.genre,
              idea: job.idea,
              prompt: job.prompt,
            );
          }(),
    ];

/// The little ones' seven cells, each in both languages (14 jobs) on the standard drawings:
/// cell i in German on drawing i mod 6 and in English three drawings on, so every drawing is
/// written in both languages and no cell meets the same drawing twice.
List<CheckJob> littleJobs(Matrix matrix) {
  final drawings = matrix.setMDefault;
  return [
    for (final (i, cell) in littleCells.indexed)
      for (final language in cleanLanguages)
        CheckJob(
          id: 'little-${cell.id}-$language',
          cell: cell.id,
          input: drawings[(i + (language == 'de' ? 0 : drawings.length ~/ 2)) %
              drawings.length],
          language: language,
          audience: 'little',
          tone: cell.tone,
          genre: cell.genre,
          idea: cell.idea,
        ),
  ];
}

/// The runs by name.
Map<String, InputsRun> runs(Matrix matrix, CleanInputs inputs) {
  final writers = cleanJobs(matrix, inputs,
      cells: writersCells(), drawings: matrix.setMDefault);
  final silent = silentJobs(matrix, inputs);
  return {
    'silent-before': (
      jobs: silent,
      samples: 1,
      deepSeek: false,
      about: 'the app before the "silent" fix'
    ),
    'silent-after': (
      jobs: silent,
      samples: 1,
      deepSeek: false,
      about: 'the app after the "silent" fix'
    ),
    'writers-G': (
      jobs: writers,
      samples: 2,
      deepSeek: false,
      about: 'the shipped writer'
    ),
    'writers-A': (
      jobs: writers,
      samples: 2,
      deepSeek: true,
      about: 'DeepSeek V4 Pro at effort none with the cards fitted to it'
    ),
    'lines': (
      jobs: cleanJobs(matrix, inputs,
          cells: {
            'child': [
              for (final c in [...matrix.cells, ...matrix.added])
                if (c.kind == CellKind.ownLines) (c.id, false),
            ],
          },
          drawings: linesDrawings),
      samples: 2,
      deepSeek: false,
      about: 'own lines with speakers, the shipped writer'
    ),
    'little': (
      jobs: littleJobs(matrix),
      samples: 1,
      deepSeek: false,
      about:
          'the little ones\' seven cells in both languages, the shipped writer'
    ),
  };
}

/// Every drawing a run of this plan writes on.
List<String> usedDrawings(Matrix matrix) =>
    {...matrix.setMDefault, ...silentDrawings, ...linesDrawings}.toList();

CraftDeck _deckOf(InputsRun run) =>
    run.deepSeek ? fittedToDeepSeek(shippedCraftDeck) : shippedCraftDeck;

/// The request the app builds for [job].
StoryRequestReady _requestOf(CheckJob job, CleanInputs inputs) => requestOf(
    inputs.inputOf(job),
    WriterPrompt(job.id, job.input, job.language, job.prompt,
        ownLines: job.ownLines,
        tone: job.tone,
        genre: job.genre,
        seed: job.idea)) as StoryRequestReady;

/// One written story of a run.
typedef Written = ({
  String run,
  int sample,
  CheckJob job,
  Map<String, Object?> record,
  StoryFile? story,
});

/// What [run] wrote, sample by sample: every record, valid or not.
List<Written> writtenOf(String run, InputsRun spec) {
  final out = <Written>[];
  for (var k = 1; Directory('$_out/$run/s$k').existsSync(); k++) {
    for (final job in spec.jobs) {
      final file = File('$_out/$run/s$k/${job.id}.json');
      if (!file.existsSync()) continue;
      final record =
          jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      // A story written for another layout of the run (another drawing or language under
      // the same id) is no story of this job.
      if (record['input'] != job.input || record['language'] != job.language) {
        throw StateError('${file.path} was written for ${record['input']} in '
            '${record['language']}, the job is ${job.input} in ${job.language}: '
            'delete the run\'s stories and write them again');
      }
      StoryFile? story;
      if (record['valid'] == true) {
        final stored = decodeStory(record['story']);
        story = StoryFile('$run.s$k~${job.id}', stored.title, stored.language,
            (stored.content as ScriptedStory).script);
      }
      out.add((run: run, sample: k, job: job, record: record, story: story));
    }
  }
  return out;
}

/// Who said each of the family's own lines in [story]: `right` (the speaker it was given
/// to), `otherFigure`, `narrator` (a figure's line said by the narrator) or `lost`.
Map<String, int> ownLinesBySpeaker(
    StoryFile story, CheckJob job, CleanInputs inputs) {
  final request = _requestOf(job, inputs).request;
  final names = speakerNames(request);
  final figureOf = {
    for (final figure in request.figures)
      if (names[figure.alias] case final name?)
        name.toLowerCase(): figure.ref.toString(),
  };
  final castFigure = {
    for (final member in story.script.cast) member.id: member.figure.toString(),
  };
  final said = <({String text, String? figure})>[];
  void walk(List<TimelineStep> steps) {
    for (final step in steps) {
      switch (step) {
        case SayStep(:final speaker, :final text):
          said.add((
            text: text.trim(),
            figure: switch (speaker) {
              Narrator() => null,
              RoleSpeaker(:final role) => castFigure[role] ?? '?',
            },
          ));
        case TogetherStep(:final steps):
          walk(steps);
        default:
      }
    }
  }

  for (final scene in story.script.scenes) {
    walk(scene.travel?.during ?? const []);
    walk(scene.timeline);
  }
  final counts = {
    'right': 0,
    'otherFigure': 0,
    'narrator': 0,
    'lost': 0,
    'unknownSpeaker': 0,
  };
  var at = 0;
  for (final line in ownLinesOf(job.ownLines)) {
    final found = said.indexWhere((s) => s.text == line.text.trim(), at);
    if (found < 0) {
      counts['lost'] = counts['lost']! + 1;
      continue;
    }
    at = found + 1;
    final by = said[found].figure;
    final wanted = line.narrator ? null : figureOf[line.speaker!.toLowerCase()];
    // A speaker the drawing has no figure for is no narrator's line: counted apart, never as
    // said right.
    if (!line.narrator && wanted == null) {
      counts['unknownSpeaker'] = counts['unknownSpeaker']! + 1;
      continue;
    }
    final key = by == wanted
        ? 'right'
        : by == null
            ? 'narrator'
            : 'otherFigure';
    counts[key] = counts[key]! + 1;
  }
  return counts;
}

/// Everything said in [story], line by line: what a play's sameness is counted on (stage
/// business is written in the stage's own few English words and would be the same in every
/// play).
String spokenText(StoryFile story) {
  final out = <String>[story.title];
  void walk(List<TimelineStep> steps) {
    for (final step in steps) {
      switch (step) {
        case SayStep(:final text):
          out.add(text);
        case TogetherStep(:final steps):
          walk(steps);
        default:
      }
    }
  }

  for (final scene in story.script.scenes) {
    walk(scene.travel?.during ?? const []);
    walk(scene.timeline);
  }
  return out.join('\n');
}

final _germanName =
    RegExp(r'^(der|die|das|ein|eine)\s|\b(Kind|Hund|Katze|Ritter|Drache|Vogel|'
        r'Mädchen|Junge|Pferd|kleine[rs]?|große[rs]?)\b');

/// The counts of [written] per drawing (and over all): what the checklist asks after a run.
Map<String, Object?> countsOf(List<Written> written, CleanInputs inputs) {
  Map<String, Object?> of(Iterable<Written> all) {
    final list = all.toList();
    final valid = [
      for (final w in list)
        if (w.story != null) w,
    ];
    // The things of a job: the figures its own sheet calls a thing or scenery. That one of
    // them speaks is counted as what the writer chose, not as a fault (owner, 2026-12-29:
    // any figure may be given lines).
    final things = <String, Set<String>>{};
    Set<String> thingsOf(CheckJob job) => things.putIfAbsent(job.id, () {
          final request = _requestOf(job, inputs).request;
          final names = speakerNames(request);
          final parts = {
            for (final f
                in commissionOf(request, audience: job.audience).figures)
              f.name: f.part,
          };
          return {
            for (final figure in request.figures)
              if (parts[names[figure.alias]] case final part?
                  when part != CastPart.character)
                figure.ref.toString(),
          };
        });
    final lines = {
      'right': 0,
      'otherFigure': 0,
      'narrator': 0,
      'lost': 0,
      'unknownSpeaker': 0,
    };
    var withLines = 0, allRight = 0;
    for (final w in valid) {
      if (w.job.ownLines.isEmpty) continue;
      withLines++;
      final by = ownLinesBySpeaker(w.story!, w.job, inputs);
      for (final MapEntry(:key, :value) in by.entries) {
        lines[key] = lines[key]! + value;
      }
      if (by['right'] == ownLinesOf(w.job.ownLines).length) allRight++;
    }
    final speakers = [
      for (final w in valid) signalsOf(w.story!).linesPerRole.length,
    ];
    final narratorShare = [
      for (final w in valid)
        () {
          final s = signalsOf(w.story!);
          return s.lines == 0 ? 0.0 : s.narratorLines / s.lines;
        }(),
    ];
    return {
      'asked': list.length,
      'valid': valid.length,
      'narratorOnly': valid.where((w) => narratorOnly(w.story!)).length,
      'storiesWithThingsThatSpeak': valid
          .where((w) => thingsWithLines(w.story!, thingsOf(w.job)).isNotEmpty)
          .length,
      'thingsThatSpeak': () {
        final names = <String, int>{};
        for (final w in valid) {
          for (final name in thingsWithLines(w.story!, thingsOf(w.job))) {
            names[name] = (names[name] ?? 0) + 1;
          }
        }
        return names;
      }(),
      'medianSpeakingRoles': median(speakers),
      'meanNarratorShare': narratorShare.isEmpty
          ? null
          : double.parse(
              (narratorShare.reduce((a, b) => a + b) / narratorShare.length)
                  .toStringAsFixed(2)),
      'englishStoriesWithGermanRoleNames': valid
          .where((w) =>
              w.job.language == 'en' &&
              w.story!.script.cast.any((m) => _germanName.hasMatch(m.name)))
          .length,
      if (withLines > 0) ...{
        'storiesWithOwnLines': withLines,
        'storiesWithEveryOwnLineRight': allRight,
        'ownLines': lines,
      },
      'playRepairs': list
          .where((w) => (w.record['sends'] as List? ?? const []).any(
              (s) => (s as Map)['slot'] == 'writer' && s['repair'] == true))
          .length,
      'usd': double.parse(list
          .fold<double>(
              0, (sum, w) => sum + ((w.record['costUsd'] as num?) ?? 0))
          .toStringAsFixed(4)),
      'medianWaitSeconds':
          median([for (final w in valid) (w.record['waitMs']! as num) / 1000]),
      'failures': {
        for (final w in list)
          if (w.story == null) '${w.job.id}.s${w.sample}': w.record['failure'],
      },
    };
  }

  Map<String, Object?> sameness(String drawing) => {
        for (final language in cleanLanguages)
          language: () {
            final plays = [
              for (final w in written)
                if (w.story != null &&
                    w.job.input == drawing &&
                    w.job.language == language)
                  w,
            ];
            final cast = inputs.cast(drawing, language);
            final same = samenessOf([
              for (final w in plays) spokenText(w.story!),
            ], given: [
              cast.title ?? '',
              cast.setting ?? '',
              for (final f in cast.figures) ...[f.name, f.kind ?? ''],
              for (final w in plays) ...[
                w.job.prompt,
                ...w.job.ownLines,
                for (final m in w.story!.script.cast) m.name,
              ],
            ]);
            return {
              'stories': same.stories,
              'marks': [for (final m in same.marks) '${m.$1} (${m.$2})'],
              'withAllMarks': same.withAllMarks,
            };
          }(),
      };

  return {
    'all': of(written),
    'byDrawing': {
      for (final drawing in {for (final w in written) w.job.input})
        drawing: {
          ...of(written.where((w) => w.job.input == drawing)),
          'sameness': sameness(drawing),
        },
    },
    'byLanguage': {
      for (final language in cleanLanguages)
        language: of(written.where((w) => w.job.language == language)),
    },
    'byAudience': {
      for (final audience in {for (final w in written) w.job.audience})
        audience: of(written.where((w) => w.job.audience == audience)),
    },
  };
}

void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];
  final name = env['KRITZEL_INPUTS_RUN'];

  test('a run of plan eval-inputs: every job, each sample', () async {
    HttpOverrides.global = null; // real network for this run only
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final matrix = Matrix.load();
    final inputs = CleanInputs.load(usedDrawings(matrix));
    final run = runs(matrix, inputs)[name] ??
        (throw ArgumentError.value(name, 'KRITZEL_INPUTS_RUN'));
    final samples =
        int.tryParse(env['KRITZEL_INPUTS_SAMPLES'] ?? '') ?? run.samples;
    final provider =
        OpenAiCompatibleProvider(http: RecordingClient(http.Client(), key!));
    final shipped =
        jsonDecode(File('assets/ai_access/models.json').readAsStringSync())
            as Map<String, Object?>;
    final models = ShippedModels(
        run.deepSeek ? withWriter(shipped, deepSeek, effort: 'none') : shipped);
    final only = {
      for (final id in (env['KRITZEL_PIPELINE_CHECK_JOBS'] ?? '').split(','))
        if (id.trim().isNotEmpty) id.trim(),
    };
    final jobs = [
      for (final job in run.jobs)
        if (only.isEmpty || only.contains(job.id)) job,
    ];
    expect(jobs, isNotEmpty);
    final usedBefore = (await provider.keyStatus(key)).usageUsd;
    final budget = await startPlanRun(
        plan: plan, round: name!, keyStatus: () => provider.keyStatus(key));
    final own = double.tryParse(env['KRITZEL_INPUTS_CAP'] ?? '');
    final cap = own != null && own < budget.capUsd ? own : budget.capUsd;
    final writer = models.of(AiModelSlot.writer);
    stdout.writeln('Cap of this run: ${cap.toStringAsFixed(4)} USD; $name '
        '(${run.about}): writer $writer, $samples samples of ${jobs.length} '
        'jobs');
    var sent = 0.0;
    try {
      for (var k = 1; k <= samples; k++) {
        final dir = '$_out/$name/s$k';
        final todo = [
          for (final job in jobs)
            // Asked again: only what was never written or what a cap left out. A story the
            // writer failed stays a failure of the run.
            if (!File('$dir/${job.id}.json').existsSync() ||
                '${(jsonDecode(File('$dir/${job.id}.json').readAsStringSync()) as Map)['failure']}'
                    .startsWith('skipped'))
              job,
        ];
        if (todo.isEmpty) continue;
        await runPipelineCheck(
          apiKey: key,
          jobs: todo,
          inputs: const [],
          inputOf: inputs.inputOf,
          http: http.Client.new,
          models: models,
          capUsd: cap - sent,
          words: bundledWordLists(),
          out: dir,
          deck: run.deepSeek ? _deckOf(run) : null,
          lanes: int.tryParse(env['KRITZEL_INPUTS_LANES'] ?? '') ?? 4,
          onSpend: (usd) {
            sent += usd;
            budget.settle(0, usd);
          },
          say: (line) => stdout.writeln('s$k $line'),
        );
      }
    } finally {
      // The key's own count lags behind the last sends: wait until it holds what was sent
      // (three minutes at most), so the row is the key's count and not short of it.
      for (var i = 0; i < 18 && sent > 0; i++) {
        await Future<void>.delayed(const Duration(seconds: 10));
        try {
          final now = (await provider.keyStatus(key)).usageUsd;
          if (now - usedBefore >= sent - 0.0005) break;
        } on Object {
          break;
        }
      }
      final row = await budget.finish(
          note: '$name (${run.about}), ${jobs.length} jobs, $samples '
              '${samples == 1 ? 'sample' : 'samples'}');
      if (row.spentUsd > 0 || budget.spentUsd > 0) appendLedgerRow(row);
      stdout.writeln('Ledger: ${row.markdown}');
      provider.close();
    }
  },
      skip: storyInputsSkip ??
          (key == null || key.isEmpty || name == null
              ? 'Needs KRITZEL_EVAL_OPENROUTER_KEY and KRITZEL_INPUTS_RUN '
                  '(costs money; run by the owner)'
              : false),
      timeout: Timeout.none);

  group('the runs\' inputs', () {
    final matrix = Matrix.load();
    late final inputs = CleanInputs.load(usedDrawings(matrix));
    late final all = runs(matrix, inputs);

    test('the "silent" measurement: 16 jobs, crossed', () {
      final jobs = all['silent-before']!.jobs;
      expect(jobs, hasLength(16));
      expect({for (final j in jobs) j.id}, hasLength(16));
      expect(all['silent-after']!.jobs.map((j) => j.id), jobs.map((j) => j.id));
      final crossing = Crossing(jobs);
      for (final drawing in silentDrawings) {
        expect(crossing.count(drawing: drawing, language: 'de'), 2);
        expect(crossing.count(drawing: drawing, language: 'en'), 2);
      }
      for (final cell in silentCells) {
        expect(
            jobs.where((j) => j.cell == cell.cell && j.language == 'de').length,
            2);
      }
    });

    test(
        'the writers\' run: 24 jobs on the standard drawings, the same for '
        'both writers', () {
      final g = all['writers-G']!, a = all['writers-A']!;
      expect(g.jobs, hasLength(24));
      expect(Crossing(g.jobs).problems(), isEmpty);
      expect(Crossing(g.jobs).drawings, matrix.setMDefault.toSet());
      // Both sides get the same jobs, the same object: the input cannot differ.
      expect(identical(g.jobs, a.jobs), isTrue);
      expect(g.samples, a.samples);
      expect(a.deepSeek, isTrue);
      expect(g.deepSeek, isFalse);
      // No hard case in a standard run.
      expect(
          {for (final j in g.jobs) j.input}.intersection({...matrix.setMHard}),
          isEmpty);
    });

    test('the own-lines run: five jobs, every line with a speaker', () {
      final jobs = all['lines']!.jobs;
      expect(jobs, hasLength(5));
      final crossing = Crossing(jobs);
      for (final drawing in linesDrawings) {
        expect(
            crossing.count(drawing: drawing, language: 'de'), greaterThan(0));
        expect(
            crossing.count(drawing: drawing, language: 'en'), greaterThan(0));
      }
      for (final job in jobs) {
        expect(job.ownLines, isNotEmpty);
        expect(job.ownLines.every((l) => l.contains(': ')), isTrue);
      }
    });

    test('the little ones\' run: seven cells, each in both languages', () {
      final little = all['little']!.jobs;
      expect(little, hasLength(14));
      expect({for (final j in little) j.id}, hasLength(14));
      final crossing = Crossing(little);
      for (final drawing in matrix.setMDefault) {
        expect(
            crossing.count(drawing: drawing, language: 'de'), greaterThan(0));
        expect(
            crossing.count(drawing: drawing, language: 'en'), greaterThan(0));
      }
      for (final cell in littleCells) {
        final two = little.where((j) => j.cell == cell.id).toList();
        expect({for (final j in two) j.language}, {'de', 'en'});
        expect({for (final j in two) j.input}, hasLength(2));
      }
      for (final job in little) {
        expect(job.audience, 'little');
        expect(inputs.speakers(job.input), greaterThanOrEqualTo(2));
      }
    });

    test('the counts of a run are read from its stories', () {
      // No story on disk for a name no run has: the reader finds none and the counts are
      // empty, never a number made up.
      final none = countsOf(const [], inputs);
      expect((none['all']! as Map)['asked'], 0);
      expect(none['byDrawing'], isEmpty);
    });
  }, skip: storyInputsSkip);

  byHand();
}

/// The by-hand tools (0 USD).
void byHand() {
  final env = Platform.environment;

  test('by hand: the input check before a run', () {
    final matrix = Matrix.load();
    final inputs = CleanInputs.load(usedDrawings(matrix));
    final name = env['INPUTS_PRINT']!;
    final run = runs(matrix, inputs)[name]!;
    final out = StringBuffer()
      ..writeln('# Inputs of the run $name (${run.about})')
      ..writeln()
      ..writeln('${run.jobs.length} jobs, ${run.samples} samples each.')
      ..writeln()
      ..writeln('## Drawing × language × audience')
      ..writeln()
      ..writeln(Crossing(run.jobs).table())
      ..writeln('Tied or lopsided: '
          '${Crossing(run.jobs).problems(mostShare: 1).join('; ').ifEmpty('nothing')}')
      ..writeln()
      ..writeln('## Casts')
      ..writeln()
      ..writeln(CleanInputs.load({for (final j in run.jobs) j.input}.toList())
          .castTable())
      ..writeln('## Jobs')
      ..writeln()
      ..writeln('| Job | Drawing | Language | Audience | Tone | Genre | Idea | '
          'Wish | Own lines |')
      ..writeln('| --- | --- | --- | --- | --- | --- | --- | --- | --- |');
    for (final j in run.jobs) {
      out.writeln('| ${j.id} | ${j.input} | ${j.language} | ${j.audience} | '
          '${j.tone ?? ''} | ${j.genre ?? ''} | ${j.idea ?? ''} | ${j.prompt} | '
          '${j.ownLines.join(' / ')} |');
    }
    out
      ..writeln()
      ..writeln('## One whole request per drawing and kind of cell')
      ..writeln();
    final seen = <String>{};
    for (final j in run.jobs) {
      final kind = j.ownLines.isNotEmpty
          ? 'own lines'
          : j.prompt.isNotEmpty
              ? 'wish'
              : j.idea != null
                  ? 'idea'
                  : 'tone or genre';
      if (!seen.add('${j.input}|${j.language}|$kind')) continue;
      final commission =
          commissionOf(_requestOf(j, inputs).request, audience: j.audience);
      final prompts = PlayPrompts(_deckOf(run), commission);
      out
        ..writeln('### ${j.id} (${j.input}, ${j.language}, $kind)')
        ..writeln()
        ..writeln('```')
        ..writeln(prompts.castSheet)
        ..writeln()
        ..writeln(prompts.wishSheet)
        ..writeln('```')
        ..writeln()
        ..writeln('What the judges are told:')
        ..writeln()
        ..writeln('```')
        ..writeln(orderOf(j, inputs.castOfJob(j)))
        ..writeln('```')
        ..writeln();
    }
    final first = run.jobs.first;
    final prompts = PlayPrompts(
        _deckOf(run),
        commissionOf(_requestOf(first, inputs).request,
            audience: first.audience));
    out
      ..writeln('## The instructions of the first job (${first.id})')
      ..writeln()
      ..writeln('```')
      ..writeln(prompts.planAndPlay().instructions)
      ..writeln('```');
    final file = File('$_out/$name/inputs.md')
      ..createSync(recursive: true)
      ..writeAsStringSync(out.toString());
    stdout.writeln(file.path);
  }, skip: env['INPUTS_PRINT'] == null ? 'needs INPUTS_PRINT' : false);

  test('by hand: every job\'s playwright request, hashed', () {
    // To tell whether a change of the app changed what a run's jobs send (stories written
    // before it then stand, or are written again).
    final matrix = Matrix.load();
    final inputs = CleanInputs.load(usedDrawings(matrix));
    final name = env['INPUTS_HASH']!;
    final run = runs(matrix, inputs)[name]!;
    final out = <String, String>{};
    for (final j in run.jobs) {
      final m = PlayPrompts(_deckOf(run),
              commissionOf(_requestOf(j, inputs).request, audience: j.audience))
          .planAndPlay();
      out[j.id] = sha256
          .convert(utf8.encode('${m.instructions}\n----\n${m.user}\n----\n'
              '${_requestOf(j, inputs).request.inputText}'))
          .toString();
    }
    File('$_out/$name/request-hashes-${env['INPUTS_HASH_TAG'] ?? 'now'}.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(const JsonEncoder.withIndent(' ').convert(out));
  }, skip: env['INPUTS_HASH'] == null ? 'needs INPUTS_HASH' : false);

  test('by hand: the counts per drawing', () {
    final matrix = Matrix.load();
    final inputs = CleanInputs.load(usedDrawings(matrix));
    final all = runs(matrix, inputs);
    for (final name in env['INPUTS_COUNTS']!.split(',')) {
      final counts = countsOf(writtenOf(name, all[name]!), inputs);
      File('$_out/$name/counts.json')
          .writeAsStringSync(const JsonEncoder.withIndent(' ').convert(counts));
      stdout
        ..writeln('== $name')
        ..writeln(const JsonEncoder.withIndent(' ').convert(counts));
    }
  }, skip: env['INPUTS_COUNTS'] == null ? 'needs INPUTS_COUNTS' : false);

  test('by hand: the critic\'s selection for two runs', () {
    final matrix = Matrix.load();
    final inputs = CleanInputs.load(usedDrawings(matrix));
    final all = runs(matrix, inputs);
    final names = env['INPUTS_CRITIC']!.split(',');
    expect(names, hasLength(2));
    // One audience at a time keeps a reading short enough to be read with care.
    final audience = env['INPUTS_CRITIC_AUDIENCE'];
    final dir = '$_out/critic-${names.join('-vs-')}'
        '${audience == null ? '' : '-$audience'}';
    final texts = Directory('$dir/texts')..createSync(recursive: true);
    final written = {
      for (final name in names)
        name: [
          for (final w in writtenOf(name, all[name]!))
            if (audience == null || w.job.audience == audience) w,
        ],
    };
    String fileOf(Written w) =>
        '${texts.path}/${w.story!.id.replaceAll('~', '-')}.txt';
    final stories = <Map<String, Object?>>[];
    for (final w in written.values.expand((l) => l)) {
      if (w.story == null) continue;
      File(fileOf(w)).writeAsStringSync(storyText(w.story!.script,
          title: w.story!.title, language: w.story!.language));
      stories.add({
        'id': w.story!.id,
        'arm': w.run,
        'audience': w.job.audience,
        'language': w.job.language,
        'narrated': w.job.genre == 'narrated',
        'order': orderOf(w.job, inputs.castOfJob(w.job)),
        'file': fileOf(w),
      });
    }
    // A pair: the two runs' stories of the same sample for the same cell on the same drawing
    // (the two runs' jobs may differ in the audience: the little ones against children).
    String cellOf(Written w) =>
        '${w.job.cell}|${w.job.input}|${w.job.language}|${w.sample}';
    final second = {
      for (final w in written[names[1]]!)
        if (w.story != null) cellOf(w): w,
    };
    File('$dir/selection.json')
        .writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
      'round': 'inputs-${names.join('-vs-')}',
      'stories': stories,
      'pairs': [
        for (final w in written[names[0]]!)
          if (w.story != null)
            if (second[cellOf(w)] case final other?)
              [w.story!.id, other.story!.id],
      ],
      'questions': criticQuestions,
    }));
    stdout.writeln('$dir/selection.json: ${stories.length} stories');
  }, skip: env['INPUTS_CRITIC'] == null ? 'needs INPUTS_CRITIC' : false);

  test('by hand: the owner\'s pairs, V4 Pro against the shipped writer', () {
    final matrix = Matrix.load();
    final inputs = CleanInputs.load(usedDrawings(matrix));
    final all = runs(matrix, inputs);
    final g = writtenOf('writers-G', all['writers-G']!),
        a = writtenOf('writers-A', all['writers-A']!);
    JudgedText textOf(Written w) => JudgedText.ofStory(w.story!,
        writer: w.run,
        cell: w.job.id,
        audience: w.job.audience,
        order: orderOf(w.job, inputs.castOfJob(w.job)));
    final pairs = <StoryPair>[], shown = <PairInput>[];
    // One pair for each job; the sample shown changes from pair to pair, and where a side
    // has no valid story of that sample the other sample stands in for both sides.
    for (final (i, job) in all['writers-G']!.jobs.indexed) {
      Written? of(List<Written> list, int sample) => list
          .where((w) =>
              w.job.id == job.id && w.sample == sample && w.story != null)
          .firstOrNull;
      for (final sample in [1 + i % 2, 2 - i % 2]) {
        final x = of(g, sample), y = of(a, sample);
        if (x == null || y == null) continue;
        // The other writer stands left in half the pairs of each audience, in no regular
        // order (the page puts a pair's `a` left on every other pair).
        final otherLeft = (i * 7 + i ~/ 6) % 4 < 2;
        final id = '${x.story!.id}__vs__${y.story!.id}';
        pairs.add(pairs.length.isEven == otherLeft
            ? StoryPair(textOf(y), textOf(x), id: id)
            : StoryPair(textOf(x), textOf(y), id: id));
        shown.add(
            PairInput.ofOrder(job.input, orderOf(job, inputs.castOfJob(job))));
        break;
      }
    }
    expect(pairs, isNotEmpty);
    final page = pairsPage(
        round: 'inputs',
        count: pairs.length,
        samples: 2,
        inputs: shown,
        differs: 'the playwright\'s model and the step cards fitted to it '
            '(the shipped writer, Gemini 3.8 Flash, against DeepSeek V4 Pro). '
            'The drawing and its scan answer in the story\'s language, the '
            'cell, the audience, the language, the length and the stager are '
            'the same on both sides.',
        pairs: pairs);
    final files = page.writeTo(env['INPUTS_OWNER']!);
    stdout.writeln('${files.page.path} (${pairs.length} pairs)');
  }, skip: env['INPUTS_OWNER'] == null ? 'needs INPUTS_OWNER' : false);
}

extension on String {
  String ifEmpty(String other) => length == 0 ? other : this;
}
