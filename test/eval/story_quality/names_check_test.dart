// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart'
    show decodeStory;
import 'package:kritzel_theater/features/stories/playwright/playwright_model.dart'
    show StepIds;
import 'package:kritzel_theater/features/stories/stories.dart'
    show ScriptedStory;
import 'package:kritzel_theater/features/stories/writing/domain/play_commission_source.dart'
    show speakerNames;
import 'package:kritzel_theater/features/stories/writing/writing.dart'
    show StoryRequestReady;

import '../../features/stories/playwright/craft_deck_fixture.dart'
    show shippedCraftDeck;
import '../ai_scan_eval.dart' show RecordingClient;
import '../language_check_measure.dart' show bundledWordLists;
import '../story_eval.dart' show WriterPrompt, inputsById, requestOf;
import '../story_inputs.dart' show storyInputsSkip;
import 'cards/names_cards.dart';
import 'deck_check.dart' show criticQuestions;
import 'judges.dart';
import 'ledger.dart';
import 'matrix.dart';
import 'names_check.dart';
import 'pairs_page.dart';
import 'pipeline_check.dart';
import 'story_text.dart';

/// The names check (plan new-cards, the birthday drawing; the owner 2026-12-28: the plays of
/// the made-up drawing `birthday-table` "are basically all terrible"; costs money, run with the
/// owner's eval key):
///
///     KRITZEL_EVAL_OPENROUTER_KEY=… KRITZEL_NAMES_ARM=before|a|ab|abc \
///         flutter test test/eval/story_quality/names_check_test.dart
///
/// The app's pipeline (`pipeline_check.dart`, the shipped models) writes [namesCells] with the
/// deck of one arm of `cards/names_cards.dart`, [samples] times each. Every arm gets the same
/// drawing, wish, audience, language, tone and idea for a cell; only the one line of a step
/// card differs. Everything written goes to `build/eval/story-quality/names-check/<arm>/s<k>/`;
/// each run appends its row to the ledger under `names-check`.
///
/// - `KRITZEL_NAMES_SAMPLES`: how often each cell is written (2).
/// - `KRITZEL_PIPELINE_CHECK_JOBS`: only these stories, by id.
/// - `KRITZEL_NAMES_CAP`: this run's own cap in USD, below what the plan has left.
/// - `KRITZEL_NAMES_LANES`: how many stories are written at a time (4), and
///   `KRITZEL_NAMES_RESERVE`: the output tokens held for a send (6,000). Every send in flight
///   holds its reserve against the cap, so a run close to its cap writes fewer at a time with
///   a smaller reserve; the first run's cap of 0.15 USD an arm stopped the second samples
///   after their plays were paid for.
const plan = 'names-check';
const _out = 'build/eval/story-quality/names-check';

/// The drawing whose plays the owner found terrible.
const birthday = 'birthday-table';

/// A second drawing whose figures are listed by description, to see what the fixes do
/// elsewhere.
const control = 'sea-animals-in-tanks';

/// What each drawing shows, as the critic is told it (made-up drawings).
const pictures = {
  birthday: 'a birthday table with four children (in green, purple, pink and '
      'orange), a dog, a cake with candles, three balloons, a present and '
      'bunting.',
  control: 'sea animals in tanks.',
};

/// The heads the critic scores beside its seven in this check: what the seven have no place
/// for (the page "Story quality", "The birthday drawing").
const namesHeads = {
  'names': 'can you tell the figures apart, by a name of their own and by '
      'how they speak and act? Is every name, before the lines and in them, '
      'in the play\'s language? 1: figures nobody can tell apart, or names '
      'left in another language; 5: each is somebody.',
  'fresh': 'is this the story anyone would write from that picture (1), or '
      'one of its own that still belongs to the picture (5)?',
};

/// The check's cells: the drawing, the audience, the language and the matrix cell (its tone,
/// genre, idea, typed wish). Six on the birthday drawing (an open wish in both languages, a
/// tone for the little ones, the teens' sarcasm, an idea card, and a wish that asks for the
/// picture's own story, which fix (c) must leave alone) and one on the control.
const namesCells = <({
  String id,
  String input,
  String audience,
  String language,
  String cell
})>[
  (
    id: 'open-en',
    input: birthday,
    audience: 'child',
    language: 'en',
    cell: 'prompt-01'
  ),
  (
    id: 'open-de',
    input: birthday,
    audience: 'child',
    language: 'de',
    cell: 'prompt-01'
  ),
  (
    id: 'funny-little-en',
    input: birthday,
    audience: 'little',
    language: 'en',
    cell: 'tone-funny'
  ),
  (
    id: 'sarcastic-teen-en',
    input: birthday,
    audience: 'teen',
    language: 'en',
    cell: 'audience-sarcastic-teen'
  ),
  (
    id: 'idea-en',
    input: birthday,
    audience: 'child',
    language: 'en',
    cell: 'idea-03'
  ),
  (
    id: 'cake-wish-adult-en',
    input: birthday,
    audience: 'adult',
    language: 'en',
    cell: 'prompt-07'
  ),
  (
    id: 'control-open-en',
    input: control,
    audience: 'child',
    language: 'en',
    cell: 'prompt-01'
  ),
];

/// The check's jobs, the same for every arm and sample.
List<CheckJob> namesJobs(Matrix matrix) {
  final byId = {for (final cell in matrix.cells) cell.id: cell};
  return [
    for (final c in namesCells)
      () {
        final job = matrix.jobIn(byId[c.cell]!, 0, c.language);
        return CheckJob(
          id: c.id,
          cell: c.cell,
          input: c.input,
          language: c.language,
          audience: c.audience,
          tone: job.tone,
          genre: job.genre,
          idea: job.idea,
          prompt: job.prompt,
          ownLines: job.ownLines,
        );
      }(),
  ];
}

/// What both sides of a pair were given, for the page.
PairInput inputOf(CheckJob job) => PairInput([
      ('Drawing', job.input),
      ('Audience', job.audience),
      ('Language', job.language),
      ('Length', job.full ? 'full' : 'short'),
      ('Typed wish', job.prompt),
      ('Tone', job.tone ?? ''),
      ('Kind of story', job.genre ?? ''),
      ('Idea', job.idea ?? ''),
      ('Own lines', job.ownLines.join(' / ')),
    ]);

/// One written story of the check.
typedef _Written = ({
  String arm,
  int sample,
  CheckJob job,
  Map<String, Object?> record,
  JudgedText text,
  NameCounts counts,
});

List<_Written> _written(Matrix matrix) {
  final jobs = {for (final job in namesJobs(matrix)) job.id: job};
  final inputs = inputsById(setMInputs([birthday, control]));
  final listed = <String, Map<String, String>>{};
  Map<String, String> listedOf(CheckJob job) => listed.putIfAbsent(job.id, () {
        final build = requestOf(
            inputs[job.input]!,
            WriterPrompt(job.id, job.input, job.language, job.prompt,
                ownLines: job.ownLines,
                tone: job.tone,
                genre: job.genre,
                seed: job.idea));
        final request = (build as StoryRequestReady).request;
        final names = speakerNames(request);
        return {
          for (final figure in request.figures)
            if (names[figure.alias] case final name?)
              figure.ref.toString(): name,
        };
      });
  final out = <_Written>[];
  for (final arm in namesArms.keys) {
    for (var k = 1; Directory('$_out/$arm/s$k').existsSync(); k++) {
      for (final job in jobs.values) {
        final file = File('$_out/$arm/s$k/${job.id}.json');
        if (!file.existsSync()) continue;
        final record =
            jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
        if (record['valid'] != true) continue;
        final story = decodeStory(record['story']);
        final script = (story.content as ScriptedStory).script;
        final names = listedOf(job);
        out.add((
          arm: arm,
          sample: k,
          job: job,
          record: record,
          text: JudgedText.ofStory(
              StoryFile(
                  '$arm.s$k~${job.id}', story.title, story.language, script),
              writer: arm,
              cell: job.id,
              audience: job.audience),
          counts: countNames(
            play: [for (final line in record['play']! as List) '$line'],
            cast: [
              for (final member in script.cast)
                if (names[member.figure.toString()] case final name?)
                  (name: member.name, listed: name),
            ],
            listed: names.values,
          ),
        ));
      }
    }
  }
  return out;
}

void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];
  final arm = env['KRITZEL_NAMES_ARM'];
  final samples = int.tryParse(env['KRITZEL_NAMES_SAMPLES'] ?? '') ?? 2;

  test('the names check: one arm, every cell, each sample', () async {
    HttpOverrides.global = null; // real network for this run only
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final deck = namesArms[arm]!(shippedCraftDeck);
    final provider =
        OpenAiCompatibleProvider(http: RecordingClient(http.Client(), key!));
    final models = ShippedModels(
        jsonDecode(File('assets/ai_access/models.json').readAsStringSync())
            as Map<String, Object?>);
    final matrix = Matrix.load();
    final only = {
      for (final id in (env['KRITZEL_PIPELINE_CHECK_JOBS'] ?? '').split(','))
        if (id.trim().isNotEmpty) id.trim(),
    };
    final jobs = [
      for (final job in namesJobs(matrix))
        if (only.isEmpty || only.contains(job.id)) job,
    ];
    expect(jobs, isNotEmpty);
    final budget = await startPlanRun(
        plan: plan, round: 'names', keyStatus: () => provider.keyStatus(key));
    final own = double.tryParse(env['KRITZEL_NAMES_CAP'] ?? '');
    final cap = own != null && own < budget.capUsd ? own : budget.capUsd;
    stdout.writeln('Cap of this run: ${cap.toStringAsFixed(4)} USD; arm $arm '
        '(${namesArmChanges[arm]}), $samples samples of ${jobs.length} cells');
    var sent = 0.0;
    try {
      for (var k = 1; k <= samples; k++) {
        final dir = '$_out/$arm/s$k';
        final todo = [
          for (final job in jobs)
            if (!File('$dir/${job.id}.json').existsSync() ||
                (jsonDecode(File('$dir/${job.id}.json').readAsStringSync())
                        as Map)['valid'] !=
                    true)
              job,
        ];
        if (todo.isEmpty) continue;
        await runPipelineCheck(
          apiKey: key,
          jobs: todo,
          inputs: setMInputs([birthday, control]),
          http: http.Client.new,
          models: models,
          capUsd: cap - sent,
          words: bundledWordLists(),
          out: dir,
          deck: deck,
          lanes: int.tryParse(env['KRITZEL_NAMES_LANES'] ?? '') ?? 4,
          reserveOutputTokens:
              int.tryParse(env['KRITZEL_NAMES_RESERVE'] ?? '') ?? 6000,
          onSpend: (usd) {
            sent += usd;
            budget.settle(0, usd);
          },
          say: (line) => stdout.writeln('s$k $line'),
        );
      }
    } finally {
      // The key's own count lags behind the last sends: wait until two reads agree.
      var last = -1.0;
      for (var i = 0; i < 18 && sent > 0; i++) {
        await Future<void>.delayed(const Duration(seconds: 10));
        final double now;
        try {
          now = (await provider.keyStatus(key)).usageUsd;
        } on Object {
          break;
        }
        if (now == last) break;
        last = now;
      }
      final row = await budget.finish(
          note: 'the arm $arm, $samples samples of ${jobs.length} cells');
      if (row.spentUsd > 0 || budget.spentUsd > 0) appendLedgerRow(row);
      stdout.writeln('Ledger: ${row.markdown}');
      provider.close();
    }
  },
      skip: storyInputsSkip ??
          (key == null || key.isEmpty || !namesArms.containsKey(arm)
              ? 'Needs KRITZEL_EVAL_OPENROUTER_KEY and KRITZEL_NAMES_ARM '
                  '(costs money; run by the owner)'
              : false),
      timeout: Timeout.none);

  group('the candidates', () {
    test('each arm changes one line of a step card and nothing else', () {
      // Against the deck as it shipped before the check; `ab2` is the shipped deck.
      final before = beforeNames(shippedCraftDeck);
      expect(before.step(StepIds.play), contains(shippedSpeakers));
      expect(namesArms['ab2']!(shippedCraftDeck), same(shippedCraftDeck));
      for (final MapEntry(key: arm, value: of) in namesArms.entries) {
        final deck = of(shippedCraftDeck);
        expect(deck.cards.length, before.cards.length, reason: arm);
        expect(deck.deviceNotes, before.deviceNotes, reason: arm);
        final changed = [
          for (final (i, card) in deck.cards.indexed)
            if (card.text != before.cards[i].text) '${card.kind}/${card.id}',
        ];
        expect(
            changed,
            switch (arm) {
              'before' => isEmpty,
              'abc' || 'abc2' => unorderedEquals(['step/plan', 'step/play']),
              _ => ['step/play'],
            },
            reason: arm);
        expect(deck.step(StepIds.play),
            allOf(contains('{language}'), contains('{length}')),
            reason: arm);
      }
    });

    test('the fixes keep the plan step within its size mark', () {
      final plan = notTheFirstStory(shippedCraftDeck).step(StepIds.plan)!;
      // Plan new-cards, acceptance: the plan step grows by at most 400 characters over plan
      // writer-pipeline's (776).
      expect(plan.length, lessThanOrEqualTo(776 + 400));
    });

    test(
        'the cells: every arm writes the same seven, six on the birthday drawing',
        () {
      final jobs = namesJobs(Matrix.load());
      expect(jobs.length, 7);
      expect(jobs.where((j) => j.input == birthday).length, 6);
      expect({for (final j in jobs) j.id}.length, 7);
      for (final job in jobs) {
        expect(inputOf(job).rows, isNotEmpty);
      }
    }, skip: storyInputsSkip);
  });

  group('the counts', () {
    const listed = ['Kind in Grün', 'Kind in Lila', 'der Hund', 'der Tisch'];
    test('a play that keeps the listed names', () {
      final counts = countNames(play: [
        'TITLE: The cake',
        '[Afternoon; Kind in Grün stands by the table]',
        'Narrator: The candles burn.',
        'Kind in Grün: Blow them out!',
        'der Hund: Woof.',
        'Kind in Grün: Not you, Kind in Lila.',
      ], cast: [
        (name: 'Kind in Grün', listed: 'Kind in Grün'),
        (name: 'der Hund', listed: 'der Hund'),
      ], listed: listed);
      expect(counts.kept, 2);
      expect(counts.renamed, 0);
      expect(counts.listedInSpeech, 1);
      expect(counts.plotMarks, ['dog', 'cake', 'candles', 'blowingOut']);
      expect(counts.topSpeaker, 'Kind in Grün');
      expect(counts.speakers, 2);
    });

    test('a play with names of its own says who is who', () {
      final counts = countNames(play: [
        'TITLE: Five',
        '[Mila, the child in green ("Kind in Grün"), climbs on the chair]',
        'Mila: I count to five.',
        '[Bruno, the dog (“der Hund”), yawns; Tom ("Kind in Grün") waves]',
        'Bruno: Four.',
        'Tom: Three.',
        'the table: Two.',
        'Ghost: One.',
      ], cast: [
        (name: 'Mila', listed: 'Kind in Grün'),
        (name: 'Bruno', listed: 'der Hund'),
        (name: 'Tom', listed: 'Kind in Lila'),
        (name: 'the table', listed: 'der Tisch'),
      ], listed: listed);
      expect(counts.kept, 0);
      expect(counts.given, 3);
      expect(counts.said, 2);
      expect(counts.wrongFigure, 1); // Tom is said to be the child in green
      expect(counts.unsaid, 1); // the table
      expect(counts.labelsNotCast, 1); // Ghost
      expect(counts.listedInSpeech, 0);
      expect(sumNames([counts])['renamed'], 4);
    });
  });

  byHand();
}

/// By hand, 0 USD (everything stays below build/ or goes where `NAMES_PAGE_DIR` says):
///
/// - `NAMES_COUNTS=1`: the counts per arm, on the birthday drawing and on the control, as
///   `counts.json`, and every story's names as a line.
/// - `NAMES_CRITIC=1`: the blind critic's selection for `critic_brief.dart`: every valid
///   story, and per cell and sample the pairs `before` against each other arm.
/// - `NAMES_OWNER_ARM=a|ab|abc`: the owner's pairs, `before` against that arm, each cell's
///   samples side by side, as `pairs-names<arm>.html` with its key in `NAMES_PAGE_DIR` (the
///   code's prefix is `KT-names<arm>-`).
void byHand() {
  final env = Platform.environment;

  test('by hand: the counts', () {
    final all = _written(Matrix.load());
    final report = <String, Object?>{};
    for (final arm in namesArms.keys) {
      final own = all.where((w) => w.arm == arm).toList();
      report[arm] = {
        'birthday': sumNames(
            own.where((w) => w.job.input == birthday).map((w) => w.counts)),
        'birthdayEnglish': sumNames(own
            .where((w) => w.job.input == birthday && w.job.language == 'en')
            .map((w) => w.counts)),
        'control': sumNames(
            own.where((w) => w.job.input == control).map((w) => w.counts)),
        'words': [for (final w in own) w.record['words']],
        'repairs': own.fold<int>(
            0, (n, w) => n + (w.record['repairs']! as List).length),
        'wordsChanged': own.where((w) => w.record['wordsKept'] == false).length,
        'costUsd': own.fold<double>(
            0, (n, w) => n + (w.record['costUsd']! as num).toDouble()),
      };
      for (final w in own) {
        stdout.writeln('$arm s${w.sample} ${w.job.id}: '
            '${jsonEncode(w.counts.toJson())}');
      }
    }
    File('$_out/counts.json').writeAsStringSync(pretty(report));
    stdout.writeln(pretty(report));
  }, skip: env['NAMES_COUNTS'] == null ? 'needs NAMES_COUNTS' : false);

  test('by hand: the critic\'s selection', () {
    final all = _written(Matrix.load());
    final texts = Directory('$_out/texts')..createSync(recursive: true);
    String fileOf(JudgedText t) =>
        '${texts.path}/${t.id.replaceAll('~', '-')}.txt';
    for (final w in all) {
      File(fileOf(w.text)).writeAsStringSync(w.text.stageText ?? w.text.text);
    }
    _Written? of(String arm, int sample, String job) => all
        .where((w) => w.arm == arm && w.sample == sample && w.job.id == job)
        .firstOrNull;
    File('$_out/critic-selection.json').writeAsStringSync(pretty({
      'round': 'names',
      'stories': [
        for (final w in all)
          {
            'id': w.text.id,
            'arm': w.arm,
            'audience': w.job.audience,
            'language': w.job.language,
            'file': fileOf(w.text),
            'picture': pictures[w.job.input],
          },
      ],
      'moreHeads': namesHeads,
      'pairs': [
        for (final w in all.where((w) => w.arm == 'before'))
          for (final arm in namesArms.keys.skip(1))
            if (of(arm, w.sample, w.job.id) case final other?)
              [w.text.id, other.text.id],
      ],
      'questions': criticQuestions,
    }));
    stdout.writeln('${all.length} stories');
  }, skip: env['NAMES_CRITIC'] == null ? 'needs NAMES_CRITIC' : false);

  test('by hand: the owner\'s pairs', () {
    final arm = env['NAMES_OWNER_ARM']!;
    final all = _written(Matrix.load());
    final pairs = <StoryPair>[], inputs = <PairInput>[];
    var samples = 0;
    for (final w in all.where((w) => w.arm == 'before')) {
      final other = all
          .where((o) =>
              o.arm == arm && o.sample == w.sample && o.job.id == w.job.id)
          .firstOrNull;
      if (other == null) continue;
      if (w.sample > samples) samples = w.sample;
      // The fixed side stands left on every other pair, in no regular order.
      final left = (pairs.length * 7 + w.sample) % 3 == 0;
      final id = '${w.text.id}__vs__${other.text.id}';
      pairs.add(left
          ? StoryPair(other.text, w.text, id: id)
          : StoryPair(w.text, other.text, id: id));
      inputs.add(inputOf(w.job));
    }
    expect(pairs, isNotEmpty);
    final page = pairsPage(
        // The arm is part of the round's name, so a code names its page.
        round: 'names$arm',
        count: pairs.length,
        samples: samples,
        inputs: inputs,
        differs: 'one side was written with the shipped cards, the other with '
            'these changes to the playwright\'s step cards: '
            '${namesArmChanges[arm]}. The drawing, the wish, the audience, '
            'the language, the tone, the idea, the models and the stager are '
            'the same.',
        pairs: pairs);
    final files = page.writeTo(env['NAMES_PAGE_DIR'] ?? '$_out/owner-$arm');
    stdout.writeln('${files.page.path} (${pairs.length} pairs)');
  }, skip: env['NAMES_OWNER_ARM'] == null ? 'needs NAMES_OWNER_ARM' : false);
}
