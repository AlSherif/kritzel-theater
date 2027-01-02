// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_result.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/library/library.dart'
    show translationTargetOf;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/translation/data/translation_format.dart';
import 'package:kritzel_theater/features/stories/writing/data/openrouter_script_author.dart';
import 'package:kritzel_theater/features/stories/translation/data/openrouter_story_translator.dart';
import 'package:kritzel_theater/features/stories/translation/translation.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';
import 'send_hooks.dart';

import 'ai_scan_eval.dart' show RecordingClient;
import '../features/stories/playwright/craft_deck_fixture.dart';

// "Translate this story"'s live check (plan versions-and-translation, T6, Decision 9): six of
// the sample stories (three German, three English) translated into the other language on the
// story slot's default model, through the app's own gateway, client and translator
// (`data_collection: deny`); counted: valid, every text within the asked and the stored
// limits, role names changed. Then Decision 8: two English stories written from figures with
// German names, their role names checked. The key comes from the environment only and is
// never written.

/// The sample stories translated.
const translationSamples = [
  'sample-story-elephant-de',
  'sample-story-dog-de',
  'sample-story-spell-de',
  'sample-story-elephant-en',
  'sample-story-knights-en',
  'sample-story-kitchen-en',
];

/// The German figure names of the two English stories (Decision 8), with the English words
/// they should become (any of them counts).
const roleNameCases = <String, Map<String, List<String>>>{
  'hedgehog-and-owl': {
    'Igel': ['hedgehog'],
    'Eule': ['owl'],
  },
  'fox-and-cat': {
    'Fuchs': ['fox'],
    'Katze': ['cat', 'kitty', 'kitten'],
  },
};

final class TranslationEvalConfig {
  TranslationEvalConfig({
    required this.apiKey,
    this.samples = translationSamples,
    this.roleNames = true,
    this.model = 'meta/muse-ember-1.1',
    this.effort = 'low',
    this.budgetUsd = 0.05,
    required this.reportPath,
    required this.rawDir,
  });

  final String apiKey;
  final List<String> samples;

  /// Whether the two English stories from German figure names are written (Decision 8).
  final bool roleNames;
  final String model;
  final String? effort;

  /// The run stops before a send that could pass it (a translation is counted at
  /// [_translationReserveUsd], a story at [_storyReserveUsd]).
  final double budgetUsd;
  final String reportPath;
  final String rawDir;
}

const _translationReserveUsd = 0.006;
const _storyReserveUsd = 0.012;

/// One sample's translation.
final class TranslationRun {
  TranslationRun(this.sample, this.from, this.to);

  final String sample, from, to;
  String? failure;
  int texts = 0;
  bool valid = false;

  /// Texts over the limit the translator was asked for, and over the stored one.
  int overAsked = 0, overStored = 0;

  /// Role names: (original, translated).
  final names = <(String, String)>[];
  String? title;
  double costUsd = 0;
  int sends = 0, ms = 0;

  int get namesChanged => names.where((n) => n.$1 != n.$2).length;
}

/// One English story from German figure names (Decision 8).
final class RoleNameRun {
  RoleNameRun(this.name);

  final String name;
  String? failure;

  /// The figure's German name → the role name the story gave it (null: not cast).
  final cast = <String, String?>{};
  double costUsd = 0;
  int sends = 0;

  /// The cast German names that became one of the expected English words.
  int translatedOf(Map<String, List<String>> expected) => [
        for (final MapEntry(:key, :value) in cast.entries)
          if (value != null &&
              expected[key]!.any((w) => value.toLowerCase().contains(w)))
            key
      ].length;

  int get castCount => cast.values.where((v) => v != null).length;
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

/// The sample story [name] as the app installs it.
Story loadSample(String name) => decodeStory(jsonDecode(
    File('assets/samples/stories/$name.story.json').readAsStringSync()));

StoryScript _scriptOf(Story story) => switch (story.content) {
      ScriptedStory(:final script) => script,
    };

/// The request for an English story with [names] as the figures' German names: one stage set
/// of one paper screen with the figures side by side.
StoryRequestBuild roleNameRequestOf(String id, List<String> names) {
  final now = DateTime.utc(2026, 12, 21);
  final set = StageSet(
    id: StageSetId('role-names-$id'),
    title: 'Garten',
    screens: [
      StageScreen(base: const PaperScreenBase(), figures: [
        for (final (i, _) in names.indexed)
          PlacedFigure(
            figure: FigureRef('$id-f$i'),
            x: 0.3 + 0.4 * i,
            y: 0.9,
            role: StageRole.actor,
            makesSounds: true,
          ),
      ]),
    ],
    createdAt: now,
    updatedAt: now,
  );
  return buildStoryRequest(
    StoryBrief(
        prompt: 'A short story about these two friends playing.',
        stageSets: [set.id]),
    deck: shippedCraftDeck,
    language: 'en',
    stageSets: [set],
    facts: {
      for (final (i, name) in names.indexed)
        FigureRef('$id-f$i'):
            FigureFacts(name: name, role: StageRole.actor, makesSounds: true),
    },
  );
}

/// Runs the translations and the role-name stories within the budget; writes the report and
/// the raw answers.
Future<({List<TranslationRun> translations, List<RoleNameRun> roleNames})>
    runTranslationEvaluation(TranslationEvalConfig config,
        {required RecordingClient Function() http,
        void Function(String line)? progress}) async {
  final say = progress ?? (_) {};
  final client = http();
  final gateway = PolicyGateway(
    consent: const _Consent(),
    keys: _Key(config.apiKey),
    models: _Model(config.model),
    provider: SendHooks(
        OpenAiCompatibleProvider(
            http: client, reasoningEffort: (_, __) async => config.effort),
        after: _CountingGateway.countSend),
  );
  if (Directory(config.rawDir).existsSync()) {
    Directory(config.rawDir).deleteSync(recursive: true);
  }
  var spent = 0.0;
  final translations = <TranslationRun>[];
  final roleNames = <RoleNameRun>[];
  try {
    for (final sample in config.samples) {
      final story = loadSample(sample);
      final to = translationTargetOf(story.language);
      final run = TranslationRun(sample, story.language, to);
      translations.add(run);
      if (spent + _translationReserveUsd > config.budgetUsd) {
        run.failure = 'skipped: budget';
        say('$sample: skipped (budget)');
        continue;
      }
      final script = _scriptOf(story);
      final texts = storyTexts(script);
      run.texts = texts.length;
      final counting = _CountingGateway(gateway, client);
      final watch = Stopwatch()..start();
      try {
        final result = await OpenRouterStoryTranslator(counting)
            .translate(texts, story.title, from: story.language, to: to);
        run.title = result.title;
        _writeRaw(config.rawDir, '$sample.$to.json', result.answer);
        for (final t in texts) {
          final translated = result.texts[t.id]!;
          final length = translated.runes.length;
          if (length > askedLimitOf(t.kind, t.text)) run.overAsked++;
          if (length > t.maxLength) run.overStored++;
          if (t.kind == ScriptTextKind.name) {
            run.names.add((t.text, translated));
          }
        }
        switch (withTexts(script, result.texts)) {
          case Edited(script: final s) || Unchanged(script: final s):
            run.valid = validateScript(withoutRecordings(s)) is ValidScript;
          case EditRefused(:final reason):
            run.failure = 'refused: ${reason.name}';
        }
      } on TranslationProblem catch (problem) {
        run.failure = problem.toString();
      }
      run
        ..ms = watch.elapsedMilliseconds
        ..costUsd = counting.costUsd
        ..sends = counting.sends;
      spent += run.costUsd;
      say('$sample → $to: ${run.failure ?? '"${run.title}", valid ${run.valid}, '
              'names ${run.namesChanged}/${run.names.length} changed'} '
          '(spent \$${spent.toStringAsFixed(4)})');
    }

    if (config.roleNames) {
      for (final MapEntry(key: name, value: expected)
          in roleNameCases.entries) {
        final run = RoleNameRun(name);
        roleNames.add(run);
        if (spent + _storyReserveUsd > config.budgetUsd) {
          run.failure = 'skipped: budget';
          say('$name: skipped (budget)');
          continue;
        }
        final counting = _CountingGateway(gateway, client);
        switch (roleNameRequestOf(name, expected.keys.toList())) {
          case StoryRequestTooMuch():
            run.failure = 'too much';
          case StoryRequestReady(:final request):
            try {
              final story =
                  await OpenRouterScriptAuthor(counting).write(request);
              for (final (i, german) in expected.keys.indexed) {
                run.cast[german] = story.script.cast
                    .where((c) => c.figure.id == '$name-f$i')
                    .firstOrNull
                    ?.name;
              }
              _writeRaw(config.rawDir, '$name.story.json', {
                'title': story.title,
                'cast': [
                  for (final c in story.script.cast)
                    {'name': c.name, 'figure': c.figure.id},
                ],
              });
            } on AuthorProblem catch (problem) {
              run.failure = problem.runtimeType.toString();
            }
        }
        run
          ..costUsd = counting.costUsd
          ..sends = counting.sends;
        spent += run.costUsd;
        say('$name: ${run.failure ?? run.cast.toString()} '
            '(spent \$${spent.toStringAsFixed(4)})');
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
    ..writeAsStringSync(translationReport(config, translations, roleNames));
  return (translations: translations, roleNames: roleNames);
}

void _writeRaw(String dir, String name, Object? json) => File('$dir/$name')
  ..createSync(recursive: true)
  ..writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(json)}\n');

String _usd(double usd) => '\$${usd.toStringAsFixed(4)}';

/// The report: one row per translation, the role-name stories, the totals.
String translationReport(TranslationEvalConfig config,
    List<TranslationRun> translations, List<RoleNameRun> roleNames) {
  final cost = translations.fold(0.0, (a, r) => a + r.costUsd) +
      roleNames.fold(0.0, (a, r) => a + r.costUsd);
  final valid = translations.where((r) => r.valid).length;
  final b = StringBuffer()
    ..writeln('# "Translate this story": live check')
    ..writeln()
    ..writeln('Model ${config.model} (${config.effort}), translation format '
        'v$translationLlmFormatVersion.')
    ..writeln()
    ..writeln('| Sample | To | Result | Texts | Over asked / stored | '
        'Names changed | Sends | Cost |')
    ..writeln('|---|---|---|---|---|---|---|---|');
  for (final r in translations) {
    b.writeln('| ${r.sample} | ${r.to} | '
        '${r.failure ?? '"${r.title}", ${r.valid ? 'valid' : 'INVALID'}, ${r.ms} ms'} | '
        '${r.texts} | ${r.overAsked} / ${r.overStored} | '
        '${r.namesChanged}/${r.names.length} | ${r.sends} | ${_usd(r.costUsd)} |');
  }
  b
    ..writeln()
    ..writeln('Role names (original → translated):')
    ..writeln();
  for (final r in translations) {
    if (r.names.isEmpty) continue;
    b.writeln('- ${r.sample}: ${[
      for (final (from, to) in r.names) '$from → $to'
    ].join('; ')}');
  }
  if (roleNames.isNotEmpty) {
    b
      ..writeln()
      ..writeln('English stories from German figure names (Decision 8):')
      ..writeln()
      ..writeln('| Case | Cast | Translated | Sends | Cost |')
      ..writeln('|---|---|---|---|---|');
    for (final r in roleNames) {
      final expected = roleNameCases[r.name]!;
      b.writeln('| ${r.name} | ${r.failure ?? [
                for (final MapEntry(:key, :value) in r.cast.entries)
                  '$key → ${value ?? '(not cast)'}'
              ].join('; ')} | '
          '${r.translatedOf(expected)}/${r.castCount} | ${r.sends} | '
          '${_usd(r.costUsd)} |');
    }
  }
  b
    ..writeln()
    ..writeln('Translations valid: $valid of ${translations.length}; cost '
        '${_usd(cost)} (budget ${_usd(config.budgetUsd)}).');
  return b.toString();
}
