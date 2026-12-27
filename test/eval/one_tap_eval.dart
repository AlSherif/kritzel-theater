// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_result.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_response.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart'
    show DefaultRole;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/data/openrouter_script_author.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import '../support/test_photos.dart';
import 'ai_scan_eval.dart' show PreparedPhoto, RecordingClient;
import 'ai_wishes_report.dart' show askedJson, wishesTable;
import 'cut_out/cut_out_paths.dart';
import 'send_hooks.dart';
import '../features/stories/playwright/craft_deck_fixture.dart';

// The one-tap chain's live check (plan one-tap-story, T6): per test photo the scan with a
// prompt that names one figure as its hint, the cut assist with the AI's boxes (the fallback
// path: the cut-out model doesn't run on the host; the model path is measured in the cut-out
// fix), the whole-figure check of every expected actor, then a story written from those
// figures with the same prompt. The requests go through the app's own gateway and client
// (`data_collection: deny`); the key comes from the environment only and is never written.

/// The prompt per test photo: one figure named, as a family would. A photo of another
/// `KRITZEL_PHOTOS_DIR` without an entry runs without a prompt.
const oneTapPrompts = <String, ({String prompt, String name})>{
  'knights-and-dragon-sideways': (
    prompt: 'Der größte Ritter ist der Papa und heißt Konrad.',
    name: 'Konrad'
  ),
  'dog-on-a-rug-sideways': (prompt: 'Der Hund heißt Bello.', name: 'Bello'),
  'painted-elephant-with-balloons': (
    prompt: 'Der Elefant heißt Emil.',
    name: 'Emil'
  ),
  'pencil-robots-sideways': (
    prompt: 'Der runde Roboter heißt Bolt.',
    name: 'Bolt'
  ),
  'sea-animals-in-tanks': (prompt: 'Der Oktopus heißt Otto.', name: 'Otto'),
  'boy-in-the-kitchen': (prompt: 'Der Junge heißt Ben.', name: 'Ben'),
  'night-camp-with-moon': (prompt: 'Der Fuchs heißt Rufus.', name: 'Rufus'),
  'tadpole-family': (prompt: 'Der große Blaue heißt Blubb.', name: 'Blubb'),
  'birthday-table': (prompt: 'Der Hund heißt Struppi.', name: 'Struppi'),
  'snail-garden-watercolour': (
    prompt: 'Die Schnecke heißt Schnecki.',
    name: 'Schnecki'
  ),
  'finger-paint-caterpillar-sideways': (
    prompt: 'Die Raupe heißt Rosalie.',
    name: 'Rosalie'
  ),
  'pony-under-a-rainbow': (
    prompt: 'Das Pony heißt Pünktchen.',
    name: 'Pünktchen'
  ),
  'boats-on-the-lake': (prompt: 'Die Ente heißt Watschel.', name: 'Watschel'),
  'street-with-cars-sideways': (
    prompt: 'Das rote Auto heißt Flitzer.',
    name: 'Flitzer'
  ),
  'kite-over-the-meadow': (prompt: 'Der Hase heißt Hoppel.', name: 'Hoppel'),
  'beach-day': (prompt: 'Der Delfin heißt Fini.', name: 'Fini'),
  'road-by-the-river-sideways': (prompt: 'Die Kuh heißt Berta.', name: 'Berta'),
};

final class OneTapEvalConfig {
  OneTapEvalConfig({
    required this.apiKey,
    required this.photos,
    this.visionModel = 'meta/muse-ember-1.1',
    this.storyModel = 'meta/muse-ember-1.1',
    this.visionEffort = 'minimal',
    this.storyEffort = 'low',
    this.budgetUsd = 0.10,
    this.language = 'de',
    this.withPrompt = true,
    required this.reportPath,
    required this.rawDir,
  });

  final String apiKey;
  final List<TruthPhoto> photos;
  final String visionModel, storyModel;
  final String? visionEffort, storyEffort;

  /// The run stops before a send that could pass it (a scan is counted at
  /// [_scanReserveUsd], a story at the writer's three sends).
  final double budgetUsd;
  final String language;

  /// Without it the run sends no prompt (the scan without a hint, the story without a wish).
  final bool withPrompt;
  final String reportPath;
  final String rawDir;
}

const _scanReserveUsd = 0.004;
const _storyReserveUsd = 0.012;

/// One photo's run.
final class OneTapPhotoRun {
  OneTapPhotoRun(this.photo, this.prompt, this.name);

  final String photo, prompt, name;
  String? scanFailure;
  DrawingAnalysis? scan;
  double scanCostUsd = 0;
  int scanMs = 0;

  /// Per expected actor: the whole-figure check of its cut-out (fallback path).
  final actors = <String, String>{};
  String? storyFailure;
  AuthoredStory? story;
  double storyCostUsd = 0;
  int storyMs = 0;
  int storySends = 0;

  bool get scanNamed =>
      scan?.figures.any((f) => f.name?.contains(name) ?? false) ?? false;
  bool get storyNamed =>
      story?.script.cast.any((c) => c.name.contains(name)) ?? false;
  int get actorsWhole => actors.values.where((r) => r == 'pass').length;
  double get costUsd => scanCostUsd + storyCostUsd;
}

final class _Consent implements ConsentCheck {
  const _Consent();

  @override
  Future<bool> hasCurrentConsent() async => true;
}

final class _Key implements KeyStore {
  const _Key(this._key);

  final String _key;

  @override
  Future<String?> read() async => _key;

  @override
  Future<void> write(String key) => throw UnsupportedError('read only');

  @override
  Future<void> delete() => throw UnsupportedError('read only');
}

final class _Models implements ModelChoice {
  const _Models(this.vision, this.story);

  final String vision, story;

  @override
  Future<String> modelFor(AiModelSlot slot) async => switch (slot) {
        AiModelSlot.vision => vision,
        AiModelSlot.story || AiModelSlot.writer => story,
      };
}

/// Counts what the sends cost (since plan provider-port the gateway's one repair sends inside
/// one `complete`, so the gateway's provider reports each send: [countSend], hooked in with
/// [SendHooks]); the newest counter counts.
final class _CountingGateway implements AiGateway {
  _CountingGateway(this._inner, this._client) {
    _current = this;
  }

  static _CountingGateway? _current;

  final AiGateway _inner;
  final RecordingClient _client;
  double costUsd = 0;
  int sends = 0;

  /// The provider's hook after each send: counts it on the newest counter.
  static void countSend(AiRequest _, AiResult? result, AiFailure? __) {
    final counter = _current;
    if (counter == null) return;
    counter.sends++;
    counter.costUsd +=
        counter._client.last.costUsd ?? result?.usage.costUsd ?? 0;
  }

  @override
  Future<AiResult> complete(AiRequest request) => _inner.complete(request);

  @override
  Future<CostEstimate?> estimate(AiRequest request) => _inner.estimate(request);
}

StageRole _roleOf(DefaultRole? role) => switch (role) {
      DefaultRole.fixed => StageRole.fixed,
      DefaultRole.movable => StageRole.movable,
      DefaultRole.actor || null => StageRole.actor,
    };

/// The story request for [analysis]'s figures as the one-tap flow gives them: one stage set of
/// one paper screen with every figure the AI found where it stands, the prompt as the wish.
StoryRequestBuild oneTapRequestOf(
    String photo, DrawingAnalysis analysis, String prompt, String language) {
  final now = DateTime.utc(2026, 12, 20);
  final placed = [
    for (final (i, f) in analysis.figures.indexed)
      if (f.box case final box?)
        PlacedFigure(
          figure: FigureRef('$photo-f$i'),
          x: (box.x0 + box.x1) / 2,
          y: box.y1.clamp(0.05, 1.0),
          role: _roleOf(f.role),
          makesSounds: f.makesSounds ?? f.role == DefaultRole.actor,
        ),
  ];
  final set = StageSet(
    id: StageSetId('one-tap-$photo'),
    title: analysis.drawing.stageSetTitle,
    setting: analysis.drawing.setting,
    screens: [StageScreen(base: const PaperScreenBase(), figures: placed)],
    createdAt: now,
    updatedAt: now,
  );
  return buildStoryRequest(
    StoryBrief(prompt: prompt.isEmpty ? null : prompt, stageSets: [set.id]),
    deck: shippedCraftDeck,
    language: language,
    stageSets: [set],
    facts: {
      for (final (i, f) in analysis.figures.indexed)
        FigureRef('$photo-f$i'): FigureFacts(
          name: f.name,
          role: _roleOf(f.role),
          makesSounds: f.makesSounds ?? f.role == DefaultRole.actor,
          what: f.what,
          summary: f.summary,
          sizeClass: f.sizeClass?.name,
          drawingTitle: analysis.drawing.title,
        ),
    },
  );
}

/// Runs the chain on every photo within the budget and writes the report and the raw answers.
Future<List<OneTapPhotoRun>> runOneTapEvaluation(OneTapEvalConfig config,
    {required RecordingClient Function() http,
    void Function(String line)? progress}) async {
  final say = progress ?? (_) {};
  final client = http();
  OpenAiCompatibleProvider provider() => OpenAiCompatibleProvider(
      http: client,
      reasoningEffort: (slot, _) async => switch (slot) {
            AiModelSlot.vision => config.visionEffort,
            AiModelSlot.story || AiModelSlot.writer => config.storyEffort,
          });
  final gateway = PolicyGateway(
    consent: const _Consent(),
    keys: _Key(config.apiKey),
    models: _Models(config.visionModel, config.storyModel),
    provider: SendHooks(provider(), after: _CountingGateway.countSend),
  );
  if (Directory(config.rawDir).existsSync()) {
    Directory(config.rawDir).deleteSync(recursive: true);
  }
  var spent = 0.0;
  final runs = <OneTapPhotoRun>[];
  try {
    for (final truth in config.photos) {
      final asked = oneTapPrompts[truth.name] ?? (prompt: '', name: '');
      final prompt = config.withPrompt ? asked.prompt : '';
      final run = OneTapPhotoRun(truth.name, prompt, asked.name);
      runs.add(run);
      if (spent + _scanReserveUsd + _storyReserveUsd > config.budgetUsd) {
        run
          ..scanFailure = 'skipped: budget'
          ..storyFailure = 'skipped: budget';
        say('${truth.name}: skipped (budget)');
        continue;
      }
      final photo = PreparedPhoto(truth);
      final watch = Stopwatch()..start();
      try {
        final answer = await gateway
            .complete(scanRequest(photo.sent, config.language, hint: prompt));
        run
          ..scanCostUsd = client.last.costUsd ?? answer.usage.costUsd ?? 0
          ..scan = parseScan(answer.json,
              model: client.last.answeredBy ?? config.visionModel,
              costUsd: client.last.costUsd,
              language: config.language);
        _writeRaw(config.rawDir, '${truth.name}.scan.json', answer.json);
      } on AiFailure catch (failure) {
        run
          ..scanFailure = failure.runtimeType.toString()
          ..scanCostUsd = client.last.costUsd ?? 0;
      } on AnalysisFailure catch (failure) {
        run
          ..scanFailure = failure.runtimeType.toString()
          ..scanCostUsd = client.last.costUsd ?? 0;
      }
      run.scanMs = watch.elapsedMilliseconds;
      spent += run.scanCostUsd;
      final scan = run.scan;
      say('${truth.name}: scan ${run.scanFailure ?? '${scan!.figures.length} '
          'figures, named: ${run.scanNamed}'}');
      if (scan == null) {
        run.storyFailure = 'no scan';
        continue;
      }

      // The cut: the cut assist with the AI's boxes, each expected actor checked whole.
      final sheet = SheetRun.of(truth);
      final cut = await sheet.assisted(scan);
      for (final actor in truth.actors) {
        final j = findingFor(actor, scan.figures);
        final mask = j == null
            ? null
            : cut.where((f) => f.ai?.finding == j).firstOrNull?.mask;
        run.actors[actor.name] =
            checkWholeFigure(actor, truth.actors, mask).reason;
      }

      // The story.
      if (spent + _storyReserveUsd > config.budgetUsd) {
        run.storyFailure = 'skipped: budget';
        continue;
      }
      final counting = _CountingGateway(gateway, client);
      final author = OpenRouterScriptAuthor(counting);
      final storyWatch = Stopwatch()..start();
      switch (oneTapRequestOf(truth.name, scan, prompt, config.language)) {
        case StoryRequestTooMuch():
          run.storyFailure = 'too much';
        case StoryRequestReady(:final request):
          try {
            run.story = await author.write(request);
            _writeRaw(config.rawDir, '${truth.name}.story.json', {
              'title': run.story!.title,
              'cast': [
                for (final c in run.story!.script.cast)
                  {'name': c.name, 'figure': c.figure?.id},
              ],
              'asked': askedJson(run.story!.asked),
            });
          } on AuthorProblem catch (problem) {
            run.storyFailure = problem.runtimeType.toString();
          }
      }
      run
        ..storyMs = storyWatch.elapsedMilliseconds
        ..storyCostUsd = counting.costUsd
        ..storySends = counting.sends;
      spent += run.storyCostUsd;
      say('${truth.name}: story ${run.storyFailure ?? '"${run.story!.title}", '
          'named: ${run.storyNamed}'} (spent \$${spent.toStringAsFixed(4)})');
    }
  } finally {
    client.close();
  }
  if (client.privacyViolations > 0) {
    throw StateError('a request went without data_collection: deny');
  }
  File(config.reportPath)
    ..createSync(recursive: true)
    ..writeAsStringSync(oneTapReport(config, runs));
  // What the AI asked for (plan ai-wishes-and-test-stories): beside the report.
  File('${File(config.reportPath).parent.path}/wishes.md')
      .writeAsStringSync(wishesTable({
    for (final r in runs)
      if (r.story case final story?) r.photo: story.asked,
  }, modelOf: (_) => config.storyModel));
  return runs;
}

void _writeRaw(String dir, String name, Object? json) => File('$dir/$name')
  ..createSync(recursive: true)
  ..writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(json)}\n');

String _usd(double usd) => '\$${usd.toStringAsFixed(4)}';

/// The report: one row per photo, then the totals against the plan's acceptance.
String oneTapReport(OneTapEvalConfig config, List<OneTapPhotoRun> runs) {
  final stories = runs.where((r) => r.story != null).length;
  final named = runs.where((r) => r.scanNamed).length;
  final storyNamed = runs.where((r) => r.storyNamed).length;
  final actors = runs.fold(0, (a, r) => a + r.actors.length);
  final whole = runs.fold(0, (a, r) => a + r.actorsWhole);
  final cost = runs.fold(0.0, (a, r) => a + r.costUsd);
  final b = StringBuffer()
    ..writeln('# The one-tap chain: live check')
    ..writeln()
    ..writeln('Vision ${config.visionModel} (${config.visionEffort}), story '
        '${config.storyModel} (${config.storyEffort}), language '
        '${config.language}, ${config.withPrompt ? 'with' : 'without'} a prompt; the cut on the host with the boxes and the repair '
        '(the fallback path; the model path runs on the device).')
    ..writeln()
    ..writeln('| Photo | Prompt | Scan | Name in scan | Actors whole | Story | '
        'Name in story | Sends | Cost |')
    ..writeln('|---|---|---|---|---|---|---|---|---|');
  for (final r in runs) {
    b.writeln('| ${r.photo} | ${r.prompt} | '
        '${r.scanFailure ?? '${r.scan!.figures.length} figures, ${r.scanMs} ms'} | '
        '${r.scanNamed ? 'yes' : 'no'} | ${r.actorsWhole}/${r.actors.length}'
        '${r.actors.values.any((v) => v != 'pass') ? ' (${[
            for (final MapEntry(:key, :value) in r.actors.entries)
              if (value != 'pass') '$key: $value'
          ].join('; ')})' : ''} | '
        '${r.storyFailure ?? '"${r.story!.title}", ${r.storyMs} ms'} | '
        '${r.storyNamed ? 'yes' : 'no'} | ${r.storySends} | ${_usd(r.costUsd)} |');
  }
  b
    ..writeln()
    ..writeln('Stories: $stories of ${runs.length}; the prompt\'s name in the '
        'scan: $named of ${runs.length}, in the story\'s cast: $storyNamed of '
        '${runs.length}; actors whole: $whole of $actors; cost ${_usd(cost)} '
        '(budget ${_usd(config.budgetUsd)}).');
  return b.toString();
}
