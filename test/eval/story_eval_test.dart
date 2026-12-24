// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'ai_scan_eval.dart' show RecordingClient, evalModels;
import 'package:kritzel_theater/features/stories/writing/presentation/writing_providers.dart'
    show fixedTagLabelsIn;

import 'story_eval.dart';
import 'story_inputs.dart';
import 'story_modifiers.dart'
    show modifierPrompts, modifierRunsFrom, round2Prompts, round2RunsFrom;

/// The writer's live check (plan script-author, T5; the story spike's run before it): real,
/// paid text requests through the app's writer on the inputs built from the test photos'
/// recorded scan answers. Skipped unless `KRITZEL_EVAL_OPENROUTER_KEY` is set; CI never sets
/// it. Run from the repository root (the key never enters a file or a log):
///
/// ```sh
/// KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)" \
///   KRITZEL_EVAL_MODELS=meta/muse-ember-1.1@low,anthropic/claude-haiku-5.5@low \
///   KRITZEL_STORY_PROMPTS=kitchen-cake KRITZEL_STORY_FLOWS=write,change \
///   KRITZEL_EVAL_BUDGET_USD=0.20 flutter test test/eval/story_eval_test.dart
/// ```
///
/// Prompts: `KRITZEL_STORY_PROMPTS` (ids of `storyPrompts`, default all), or the spike's
/// modifier runs (`KRITZEL_STORY_MODIFIER_RUNS` and its id filters, see `story_modifiers.dart`),
/// or `KRITZEL_WRITER_MODIFIERS` (`tone:dreamy,genre:ballad,seed:rescue` …, Decision 16) each on
/// the prompt `KRITZEL_WRITER_BASE` (default `kitchen-cake`; `KRITZEL_WRITER_BLANK=1`: without its
/// text, as a family that gave no prompt). `KRITZEL_WRITER_LANGUAGE` (`de`, `en`)
/// asks every story in that language; `KRITZEL_WRITER_OWN_LINES` (lines split by `|`, e.g.
/// `Lina: Hallo!|Erzähler: Es war einmal.`) gives the family's own lines.
/// Round 2 of the story modifiers (plan modifiers-round-2): `KRITZEL_STORY_ROUND2` (runs of
/// `Round2Run`, or `all`; `KRITZEL_STORY_ROUND2_ROUNDS`: `r1`, `r2`, default both; filtered by
/// `KRITZEL_STORY_TONES`, `KRITZEL_STORY_SEEDS` and `KRITZEL_STORY_PROMPTS`), written to
/// `KRITZEL_WRITER_OUT=docs/evaluations/story-modifiers/round-2`.
/// `KRITZEL_STORY_FLOWS` (`write`, `change`; default `write`), `KRITZEL_EVAL_BUDGET_USD` (this
/// run's cap, default 0.20), `KRITZEL_EVAL_CONCURRENCY` (default 4), `KRITZEL_STORY_SHARDS`
/// (workers per model, default 1). `KRITZEL_STORY_LIBRARY=1` runs the story types that take from
/// the library instead (plan story-types-b-c: `libraryPrompts`, types b and c; filtered by
/// `KRITZEL_STORY_PROMPTS`). Writes to `build/eval/script-author/` (`KRITZEL_WRITER_OUT`).
void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];

  test('the writer on the test photos\' stage sets', () async {
    HttpOverrides.global = null; // real network for this run only
    List<String> list(String? value, {String split = ','}) => [
          for (final v in (value ?? '').split(split))
            if (v.trim().isNotEmpty) v.trim(),
        ];
    Set<String>? ids(String name) {
      final value = list(env[name]);
      return value.isEmpty || value.contains('all') ? null : value.toSet();
    }

    final only = list(env['KRITZEL_STORY_PROMPTS']).toSet();
    final runs = modifierRunsFrom(env);
    final modifiers = list(env['KRITZEL_WRITER_MODIFIERS']);
    final library = env['KRITZEL_STORY_LIBRARY'] == '1';
    final round2 = round2RunsFrom(env);
    final round2Rounds = list(env['KRITZEL_STORY_ROUND2_ROUNDS'] ?? 'r1,r2');
    // The audience check (plan audience-setting, Decision 7).
    final audience = env['KRITZEL_EVAL_AUDIENCE'] ?? 'child';
    final audienceCheck = env['KRITZEL_STORY_AUDIENCE_PROMPTS'] == '1';
    var prompts = <WriterPrompt>[
      if (library)
        for (final p in libraryPrompts())
          if (only.isEmpty || only.contains(p.id)) p,
      if (!library && round2.isNotEmpty)
        for (final p in round2Prompts(round2,
            rounds: round2Rounds.toSet(),
            toneIds: ids('KRITZEL_STORY_TONES'),
            seedIds: ids('KRITZEL_STORY_SEEDS')))
          if (only.isEmpty || only.contains(p.id)) p,
      if (!library && round2.isEmpty && modifiers.isNotEmpty)
        ...modifierCheckPrompts(() {
          final base = WriterPrompt.of(storyPrompts.firstWhere(
              (p) => p.id == (env['KRITZEL_WRITER_BASE'] ?? 'kitchen-cake')));
          return env['KRITZEL_WRITER_BLANK'] == '1'
              ? base.copyWith(id: '${base.id}-blank', text: '')
              : base;
        }(), modifiers),
      if (!library && round2.isEmpty && modifiers.isEmpty && runs.isNotEmpty)
        for (final p in modifierPrompts(runs,
            toneIds: ids('KRITZEL_STORY_TONES'),
            genreIds: ids('KRITZEL_STORY_GENRES'),
            seedIds: ids('KRITZEL_STORY_SEEDS'),
            inputIds: ids('KRITZEL_STORY_INPUTS')))
          WriterPrompt.of(p),
      if (!library &&
          round2.isEmpty &&
          modifiers.isEmpty &&
          runs.isEmpty &&
          !audienceCheck)
        for (final p in storyPrompts)
          if (only.isEmpty || only.contains(p.id)) WriterPrompt.of(p),
      if (audienceCheck)
        for (final p in audiencePrompts)
          if (only.isEmpty || only.contains(p.id))
            WriterPrompt.of(p).copyWith(id: '${p.id}__$audience'),
    ];
    if (env['KRITZEL_WRITER_LANGUAGE'] case final language?) {
      prompts = [
        for (final p in prompts)
          p.copyWith(id: '${p.id}__in-$language', language: language),
      ];
    }
    final own = list(env['KRITZEL_WRITER_OWN_LINES'], split: '|');
    if (own.isNotEmpty) {
      prompts = [
        for (final p in prompts)
          p.copyWith(id: '${p.id}__own-lines', ownLines: own),
      ];
    }
    final inputs = buildInputs(loadInputPhotos());
    final jobs = await runStoryEvaluation(
      StoryEvalConfig(
        apiKey: key!,
        models: evalModels(
            override: env['KRITZEL_EVAL_MODELS'],
            file: 'test/eval/story_models.json'),
        prompts: prompts,
        flows: [
          for (final f in list(env['KRITZEL_STORY_FLOWS'] ?? 'write'))
            Flow.values.byName(f),
        ],
        budgetUsd: double.parse(env['KRITZEL_EVAL_BUDGET_USD'] ?? '0.20'),
        concurrency: int.parse(env['KRITZEL_EVAL_CONCURRENCY'] ?? '4'),
        promptShards: int.parse(env['KRITZEL_STORY_SHARDS'] ?? '1'),
        out: env['KRITZEL_WRITER_OUT'] ?? writerOut,
        audience: audience,
        request: library
            ? (input, prompt) => libraryRequestOf(input, prompt, inputs,
                tagLabels: fixedTagLabelsIn)
            : null,
      ),
      inputs: inputs,
      http: () => RecordingClient(http.Client(), key),
      progress: stdout.writeln,
    );
    expect(jobs, isNotEmpty);
  },
      skip: storyInputsSkip ??
          (key == null || key.isEmpty
              ? 'Needs KRITZEL_EVAL_OPENROUTER_KEY (costs money; run by the owner)'
              : false),
      timeout: Timeout.none);
}
