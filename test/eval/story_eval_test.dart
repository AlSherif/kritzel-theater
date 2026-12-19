// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'ai_scan_eval.dart' show RecordingClient, evalModels;
import 'story_eval.dart';
import 'story_inputs.dart';
import 'story_modifiers.dart';

/// The story spike's evaluation run (plan story-generation-spike, T3): real, paid text requests
/// on the inputs built from the six real photos' recorded scan answers. Skipped unless
/// `KRITZEL_EVAL_OPENROUTER_KEY` is set; CI never sets it. Run from the repository root (the key
/// never enters a file or a log):
///
/// ```sh
/// KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)" \
///   KRITZEL_STORY_PROMPTS=room-box KRITZEL_STORY_FLOWS=c \
///   flutter test test/eval/story_eval_test.dart
/// ```
///
/// Optional: `KRITZEL_EVAL_MODELS` (comma-separated `<model>[@<effort>]`, default
/// `story_models.json`), `KRITZEL_STORY_PROMPTS` (prompt ids of `storyPrompts`, default all),
/// `KRITZEL_STORY_FLOWS` (`a`, `b`, `c`, `change`; default `c`), `KRITZEL_EVAL_BUDGET_USD`
/// (this run's cap, default 0.50), `KRITZEL_EVAL_CONCURRENCY` (models side by side, default 4).
///
/// Writes, per job (model, prompt, flow), `docs/evaluations/story-generation/raw/<model>/…json`
/// (the answers and the request metadata), the playable script under `…/scripts/<model>/` and
/// its measures into `…/results.json` (merged with earlier rounds).
///
/// The story modifiers spike (plan story-modifiers-spike) runs the same way with
/// `KRITZEL_STORY_MODIFIER_RUNS` (comma-separated `ModifierRun` names: `base`, `again`, `blank`,
/// `blankAgain`, `tones`, `genres`, `seeds`, `combos`, `revised`) and writes to
/// `docs/evaluations/story-modifiers/`. `KRITZEL_STORY_TONES`, `KRITZEL_STORY_GENRES` and
/// `KRITZEL_STORY_SEEDS` pick ids (default all; set alone, each also selects its run),
/// `KRITZEL_STORY_INPUTS` the inputs, `KRITZEL_STORY_SHARDS` the workers per model (default 4):
///
/// ```sh
/// KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)" \
///   KRITZEL_EVAL_MODELS=meta/muse-ember-1.1@low,anthropic/claude-haiku-5.5@low \
///   KRITZEL_STORY_MODIFIER_RUNS=base,again KRITZEL_EVAL_BUDGET_USD=0.40 \
///   flutter test test/eval/story_eval_test.dart
/// ```
void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];

  test('story generation on the real photos\' stage sets', () async {
    HttpOverrides.global = null; // real network for this run only
    List<String> list(String? value) => [
          for (final v in (value ?? '').split(','))
            if (v.trim().isNotEmpty) v.trim(),
        ];
    final only = list(env['KRITZEL_STORY_PROMPTS']).toSet();
    Set<String>? ids(String name) {
      final value = list(env[name]);
      return value.isEmpty || value.contains('all') ? null : value.toSet();
    }

    final runs = {
      for (final r in list(env['KRITZEL_STORY_MODIFIER_RUNS']))
        ModifierRun.values.byName(r),
      if (env['KRITZEL_STORY_TONES'] != null) ModifierRun.tones,
      if (env['KRITZEL_STORY_GENRES'] != null) ModifierRun.genres,
      if (env['KRITZEL_STORY_SEEDS'] != null) ModifierRun.seeds,
    };
    final modifiers = runs.isNotEmpty;
    final config = StoryEvalConfig(
      apiKey: key!,
      models: evalModels(
          override: env['KRITZEL_EVAL_MODELS'],
          file: 'test/eval/story_models.json'),
      prompts: modifiers
          ? modifierPrompts(runs,
              toneIds: ids('KRITZEL_STORY_TONES'),
              genreIds: ids('KRITZEL_STORY_GENRES'),
              seedIds: ids('KRITZEL_STORY_SEEDS'),
              inputIds: ids('KRITZEL_STORY_INPUTS'))
          : [
              for (final p in storyPrompts)
                if (only.isEmpty || only.contains(p.id)) p,
            ],
      flows: [
        for (final f in list(env['KRITZEL_STORY_FLOWS'] ?? 'c'))
          Flow.values.byName(f),
      ],
      budgetUsd: double.parse(env['KRITZEL_EVAL_BUDGET_USD'] ?? '0.50'),
      concurrency: int.parse(env['KRITZEL_EVAL_CONCURRENCY'] ?? '4'),
      promptShards:
          int.parse(env['KRITZEL_STORY_SHARDS'] ?? (modifiers ? '4' : '1')),
      out: modifiers ? modifiersOut : storyOut,
    );
    final jobs = await runStoryEvaluation(config,
        inputs: buildInputs(loadInputPhotos()),
        http: () => RecordingClient(http.Client(), key),
        progress: stdout.writeln);
    expect(jobs, isNotEmpty);
  },
      skip: key == null || key.isEmpty
          ? 'Needs KRITZEL_EVAL_OPENROUTER_KEY (costs money; run by the owner)'
          : false,
      timeout: Timeout.none);
}
