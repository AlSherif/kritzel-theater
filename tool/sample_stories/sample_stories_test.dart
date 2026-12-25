// SPDX-License-Identifier: AGPL-3.0-or-later

// Builds the app's sample pack (plan sample-stories): a developer tool, never shipped, run like
// the evaluations from the repository root. Without a key it rebuilds the pack offline from the
// kept answers; with the key it first writes the stories that have no answer yet (paid, within
// the budget; the key only inside the command, never printed):
//
//   KRITZEL_SAMPLES=1 flutter test tool/sample_stories/sample_stories_test.dart
//   KRITZEL_SAMPLES=1 KRITZEL_EVAL_OPENROUTER_KEY="$(cat <key file>)" \
//     flutter test tool/sample_stories/sample_stories_test.dart
//
// Optional: KRITZEL_SAMPLES_ANSWERS (the kept answers of pack 2, default
// ../kritzel-theater-evaldata/samples-2: outside the repository, every raw response under raw/;
// never `samples`, pack 1's answers on the real drawings),
// KRITZEL_SAMPLES_OUT (default assets/samples), KRITZEL_SAMPLES_BUDGET_USD (default 0.40),
// KRITZEL_SAMPLES_SPENT (spent in earlier runs), KRITZEL_SAMPLES_MODEL (default the app's story
// model, meta/muse-ember-1.1 at low effort), KRITZEL_SAMPLES_ONLY (comma-separated story ids
// to write), KRITZEL_SAMPLES_SHEETS (a folder for the privacy check's contact sheets and
// texts).

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/stories/writing/data/openrouter_script_author.dart';

import 'sample_build.dart';
import 'sample_recipe.dart';
import 'sample_sheet.dart';

void main() {
  final env = Platform.environment;
  final run = env['KRITZEL_SAMPLES'] == '1';
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];

  test('the sample pack', () async {
    HttpOverrides.global = null; // real network for this run only
    final answers = Directory(env['KRITZEL_SAMPLES_ANSWERS'] ??
        '../kritzel-theater-evaldata/samples-2');
    final out = Directory(env['KRITZEL_SAMPLES_OUT'] ?? 'assets/samples');
    final temp = await Directory.systemTemp.createTemp('sample_pack');
    final libs = await SampleLibraries.open(temp);
    try {
      final drawings = await buildSampleDrawings(say: stdout.writeln);
      await installDrawings(libs, drawings);
      final sets = await makeStageSets(libs);
      if (key != null && key.isNotEmpty) {
        final keeper =
            RawKeeper(http.Client(), key, Directory('${answers.path}/raw'));
        final only = env['KRITZEL_SAMPLES_ONLY']?.split(',').toSet();
        final effort = env['KRITZEL_SAMPLES_EFFORT'] ?? 'low';
        final author = OpenRouterScriptAuthor(PolicyGateway(
          consent: const _Consent(),
          keys: _Key(key),
          models: _Model(env['KRITZEL_SAMPLES_MODEL'] ?? 'meta/muse-ember-1.1'),
          provider: OpenAiCompatibleProvider(
              http: keeper,
              completionTimeout: const Duration(seconds: 240),
              reasoningEffort: (_, __) async => effort),
        ));
        final before = double.parse(env['KRITZEL_SAMPLES_SPENT'] ?? '0');
        await writeStories(libs, author, answers,
            recipes: [
              for (final r in storyRecipes)
                if (only == null ||
                    r.languages.any((l) => only.contains(r.storyId(l))))
                  r,
            ],
            budgetUsd:
                double.parse(env['KRITZEL_SAMPLES_BUDGET_USD'] ?? '0.40'),
            spent: before,
            say: stdout.writeln);
        stdout.writeln('This run: ${keeper.calls} requests, '
            '\$${keeper.costUsd.toStringAsFixed(4)} reported; privacy violations: '
            '${keeper.privacyViolations}');
        expect(keeper.privacyViolations, 0);
      }
      final missing = <String>[];
      final stories = await buildStories(libs, answers,
          missing: missing, say: stdout.writeln);
      if (missing.isNotEmpty) {
        stdout.writeln('Without an answer: ${missing.join(', ')}');
      }
      final home = {
        for (final language in ['de', 'en'])
          if (stories.where((s) => s.language == language).firstOrNull
              case final s?)
            language: s.id.value,
      };
      writePack(out,
          drawings: drawings, sets: sets, stories: stories, home: home);
      stdout.writeln(
          'Pack: ${drawings.length} drawings, ${sets.length} stage sets, '
          '${stories.length} stories → ${out.path}');
      if (env['KRITZEL_SAMPLES_SHEETS'] case final sheets?) {
        writeContactSheets(out, Directory(sheets));
        stdout.writeln('Contact sheets → $sheets');
      }
    } finally {
      await libs.close();
      await temp.delete(recursive: true);
    }
  },
      skip: run ? false : 'Set KRITZEL_SAMPLES=1 (builds the sample pack)',
      timeout: Timeout.none);
}

/// An HTTP client that keeps every chat completion's raw response body in [dir] (never cut or
/// dropped; no key in it), adds up the reported cost and checks every request's privacy field.
final class RawKeeper extends http.BaseClient {
  RawKeeper(this._inner, this._key, this.dir);

  final http.Client _inner;
  final String _key;
  final Directory dir;
  int calls = 0;
  double costUsd = 0;
  int privacyViolations = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final isChat = request.url.path.endsWith('/chat/completions');
    if (isChat && request is http.Request) {
      final body = jsonDecode(request.body) as Map<String, Object?>;
      final provider = body['provider'];
      if (provider is! Map || provider['data_collection'] != 'deny') {
        privacyViolations++;
      }
    }
    final response = await _inner.send(request);
    if (!isChat) return response;
    final bytes = await response.stream.toBytes();
    calls++;
    dir.createSync(recursive: true);
    final text =
        utf8.decode(bytes, allowMalformed: true).replaceAll(_key, '<key>');
    final stamp = DateTime.now().toUtc().toIso8601String().replaceAll(':', '-');
    File('${dir.path}/$stamp-$calls.json').writeAsStringSync(text);
    try {
      final usage = (jsonDecode(text) as Map)['usage'];
      if (usage is Map && usage['cost'] is num) {
        costUsd += (usage['cost'] as num).toDouble();
      }
    } on Object {
      // Not JSON: kept as it is.
    }
    return http.StreamedResponse(Stream.value(bytes), response.statusCode,
        headers: response.headers,
        reasonPhrase: response.reasonPhrase,
        request: response.request);
  }

  @override
  void close() => _inner.close();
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
