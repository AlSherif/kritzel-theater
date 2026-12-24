// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/figure_assessment_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart'
    show DefaultRole;

import '../support/test_photos.dart';
import 'ai_scan_eval.dart' show PreparedPhoto, RecordingClient;
import 'mouths_eval.dart' show askedCutouts;

// The live check of "Ask the AI again" (plan ask-the-ai-again, Decision 6): the app's
// assessment request on the test photos' cut-out actors (as the app sends them: the sprite
// on white, only figures the app asks about, long side ≥ 200 px), in two passes: as after the
// scan (the scan's recorded name and "what" sent) and with the family's names (the names of
// expected.json sent as the figure's name, the scan's "what"; then once more without the "what").
// Counted: valid answers, the
// name sent kept word for word, the role (every truth figure is an actor); the "what" listed
// next to the expected name. Through the app's own gateway and client
// (`data_collection: deny`); the key comes from the environment only and is never written.

final class AssessmentEvalConfig {
  AssessmentEvalConfig({
    required this.apiKey,
    required this.photos,
    this.model = 'meta/muse-ember-1.1',
    this.effort = 'minimal',
    this.budgetUsd = 0.05,
    this.language = 'de',
    required this.reportPath,
    required this.rawDir,
  });

  final String apiKey;
  final List<TruthPhoto> photos;
  final String model;
  final String? effort;

  /// The run stops before a send that could pass it.
  final double budgetUsd;
  final String language;
  final String reportPath;
  final String rawDir;
}

/// What one send may cost at most, so the run stops before passing the budget.
const _reserveUsd = 0.002;

/// The passes: the scan's name and "what" sent, the family's names with the scan's "what", or
/// the family's names alone (whether the answer only repeats the "what" it was sent).
enum AssessmentPass { afterScan, familyNames, familyNamesOnly }

/// One answer for one actor in one pass.
final class AssessmentAnswer {
  AssessmentAnswer(this.photo, this.actor, this.expected, this.nameSent,
      this.whatSent, this.assessment, this.failure);

  final String photo;
  final int actor;

  /// The actor's name in expected.json.
  final String expected;
  final String? nameSent;
  final String? whatSent;
  final FigureAssessment? assessment;
  final String? failure;

  bool get valid => assessment != null;
  FigureFinding? get finding => assessment?.finding;

  /// The name sent came back word for word (null: none was sent).
  bool? get nameKept => nameSent == null ? null : finding?.name == nameSent;
}

final class AssessmentPassRun {
  AssessmentPassRun(this.pass);

  final AssessmentPass pass;
  final answers = <AssessmentAnswer>[];
  int sends = 0;
  double costUsd = 0;
  final times = <int>[];
}

final class AssessmentEvalResult {
  final passes = {
    for (final p in AssessmentPass.values) p: AssessmentPassRun(p),
  };
  double spentUsd = 0;
}

({
  int answers,
  int valid,
  int named,
  int kept,
  int actors,
  int extras,
  int whatRepeated
}) assessmentCounts(AssessmentPassRun run) {
  var valid = 0, named = 0, kept = 0, actors = 0, extras = 0, repeated = 0;
  for (final a in run.answers) {
    if (!a.valid) continue;
    valid++;
    if (a.nameSent != null) named++;
    if (a.nameKept == true) kept++;
    if (a.finding!.role == DefaultRole.actor) actors++;
    if (a.assessment!.extras.isNotEmpty) extras++;
    if (a.whatSent != null && a.finding!.what == a.whatSent) repeated++;
  }
  return (
    answers: run.answers.length,
    valid: valid,
    named: named,
    kept: kept,
    actors: actors,
    extras: extras,
    whatRepeated: repeated,
  );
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

final class _Model implements ModelChoice {
  const _Model(this.model);

  final String model;

  @override
  Future<String> modelFor(AiModelSlot slot) async => model;
}

Future<AssessmentEvalResult> runAssessmentEvaluation(
    AssessmentEvalConfig config,
    {required RecordingClient Function() http,
    void Function(String line)? progress}) async {
  final say = progress ?? (_) {};
  final client = http();
  final gateway = PolicyGateway(
    consent: const _Consent(),
    keys: _Key(config.apiKey),
    models: _Model(config.model),
    provider: OpenAiCompatibleProvider(
        http: client, reasoningEffort: (_, __) async => config.effort),
  );
  if (Directory(config.rawDir).existsSync()) {
    Directory(config.rawDir).deleteSync(recursive: true);
  }
  final result = AssessmentEvalResult();
  try {
    final photos = [for (final p in config.photos) PreparedPhoto(p)];
    final cutouts = {
      for (final p in photos)
        p.truth.name: await askedCutouts(p, config.language, say: say),
    };
    for (final pass in AssessmentPass.values) {
      final run = result.passes[pass]!;
      for (final photo in photos) {
        final name = photo.truth.name;
        for (final c in cutouts[name]!) {
          if (result.spentUsd + _reserveUsd > config.budgetUsd) {
            say('budget: ${pass.name} stops at $name #${c.actor}');
            break;
          }
          final expected = photo.truth.actors[c.actor].name;
          final nameSent = pass == AssessmentPass.afterScan ? c.name : expected;
          final whatSent =
              pass == AssessmentPass.familyNamesOnly ? null : c.what;
          final watch = Stopwatch()..start();
          FigureAssessment? assessment;
          String? failure;
          try {
            final answer = await gateway.complete(figureAssessmentRequest(
                c.sent, config.language,
                name: nameSent, what: whatSent));
            _writeRaw(config.rawDir, '${pass.name}/$name-${c.actor}.json',
                answer.json);
            try {
              assessment = parseFigureAssessment(answer.json,
                  model: client.last.answeredBy ?? config.model,
                  costUsd: client.last.costUsd,
                  language: config.language);
            } on AnalysisFailure catch (f) {
              failure = f.runtimeType.toString();
            }
          } on AiFailure catch (f) {
            failure = f.runtimeType.toString();
          }
          final cost = client.last.costUsd ?? 0;
          run
            ..sends += 1
            ..costUsd += cost
            ..times.add(watch.elapsedMilliseconds);
          result.spentUsd += cost;
          final a = AssessmentAnswer(
              name, c.actor, expected, nameSent, whatSent, assessment, failure);
          run.answers.add(a);
          say('${pass.name} · $name #${c.actor} ($expected): '
              '${failure ?? '"${a.finding!.name}", ${a.finding!.what}, '
                  '${a.finding!.role?.name}'}');
        }
      }
    }
  } finally {
    client.close();
  }
  if (client.privacyViolations > 0) {
    throw StateError('a request went without data_collection: deny');
  }
  File(config.reportPath)
    ..createSync(recursive: true)
    ..writeAsStringSync(assessmentReport(config, result));
  return result;
}

void _writeRaw(String dir, String name, Object? json) => File('$dir/$name')
  ..createSync(recursive: true)
  ..writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(json)}\n');

String _usd(double usd) => '\$${usd.toStringAsFixed(4)}';

String _cell(String? text) =>
    text == null || text.isEmpty ? '–' : text.replaceAll('|', '/');

/// The report: per pass the counts, then per actor what each pass sent and got.
String assessmentReport(
    AssessmentEvalConfig config, AssessmentEvalResult result) {
  final b = StringBuffer()
    ..writeln('# Asking again for one figure (live check)')
    ..writeln()
    ..writeln(
        '${config.model} (${config.effort}), language ${config.language}.')
    ..writeln()
    ..writeln('| Pass | Sends | Valid answers | Name sent | Name kept | '
        'Role actor | "What" repeated | Extras | Time mean | Cost |')
    ..writeln('|---|---|---|---|---|---|---|---|---|---|');
  for (final run in result.passes.values) {
    final c = assessmentCounts(run);
    final mean = run.times.isEmpty
        ? 0
        : run.times.reduce((a, b) => a + b) / run.times.length / 1000;
    b.writeln('| ${run.pass.name} | ${run.sends} | ${c.valid}/${c.answers} | '
        '${c.named} | ${c.kept}/${c.named} | ${c.actors}/${c.valid} | '
        '${c.whatRepeated} | ${c.extras} | ${mean.toStringAsFixed(1)} s | ${_usd(run.costUsd)} |');
  }
  b
    ..writeln()
    ..writeln('## Per actor')
    ..writeln()
    ..writeln('| Photo | # | Expected | Scan\'s name, what | After the scan: '
        'name, what, role | Family\'s name: name, what, role | '
        'Family\'s name, no "what": name, what, role |')
    ..writeln('|---|---|---|---|---|---|---|');
  final after = result.passes[AssessmentPass.afterScan]!.answers;
  final family = result.passes[AssessmentPass.familyNames]!.answers;
  final only = result.passes[AssessmentPass.familyNamesOnly]!.answers;
  String answer(AssessmentAnswer? a) {
    if (a == null) return '–';
    if (a.failure != null) return a.failure!;
    final f = a.finding!;
    return '${_cell(f.name)}${a.nameKept == false ? ' (changed)' : ''}, '
        '${_cell(f.what)}, ${f.role?.name ?? '–'}';
  }

  for (final a in after) {
    AssessmentAnswer? of(List<AssessmentAnswer> answers) => answers
        .where((x) => x.photo == a.photo && x.actor == a.actor)
        .firstOrNull;
    b.writeln('| ${a.photo} | ${a.actor} | ${a.expected} | '
        '${_cell(a.nameSent)}, ${_cell(a.whatSent)} | ${answer(a)} | '
        '${answer(of(family))} | ${answer(of(only))} |');
  }
  b
    ..writeln()
    ..writeln(
        'Spent: ${_usd(result.spentUsd)} (budget ${_usd(config.budgetUsd)}).');
  return b.toString();
}
