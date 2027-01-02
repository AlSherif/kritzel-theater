// SPDX-License-Identifier: AGPL-3.0-or-later

// Developer player (debug and profile builds since plan tablet-effects) of the story spike (plan
// story-generation-spike, Decision 8; docs/evaluations/story-generation.md, "How to watch the stories") and the effects spike (plan
// effects-spike, T3; docs/evaluations/effects.md, "How to watch the effects"). It lives outside
// lib/, so lib/main.dart never imports it and no release build contains it; it adds no assets. It
// lists the generated stories of a bundle folder and plays the chosen one on the real stage
// (`TheaterScreen`), with the figures and plates cut from the test photos and the story's
// requested stage effects layered over it (story overlay; for a story in format v2 or later, whose
// stage plays its own effects, the overlay only labels the stage wishes); the effects lab (the
// flask in the app bar) plays every effect on a demo drawing, paper or a bundle plate; the
// lighting lab (the bulb; plan lighting-spike, docs/evaluations/lighting.md) plays the lighting
// prototypes on the demo meadow, paper or the test photos' sheets; the looks lab (the palette; plan
// looks-spike, docs/evaluations/looks.md) plays round 2's looks from the draft look definitions;
// `--dart-define=STORY_PLAYER_LIGHTS_BENCH=1` runs the lights' benchmark on the built stage (plan
// lights-and-toolkit). Stories in format v5 play their lighting steps on the stage. "Measure all"
// (the gauge; `--dart-define=KRITZEL_LAB=bench-all`, plan tablet-effects) runs every lab's
// benchmark in turn and shows one summary to copy (docs/evaluations/effects.md, "On a tablet");
// for real numbers run it in a profile build on a device:
//
//   flutter run --profile --flavor lab -t tool/story_player_main.dart --dart-define=KRITZEL_LAB=bench-all \
//     --dart-define=BENCH_DEVICE="<model and year>" -d <device>
//
// It is built as the developer lab, the flavour `lab` (owner, 2026-12-25): its own ids (Android
// app.kritzeltheater.kritzel_theater.lab, iOS app.kritzeltheater.kritzelTheater.lab, the Xcode
// scheme Lab), shown as "Kritzel Lab", so it installs beside the app instead of over it, with its
// own documents folder; debug and profile only. `python3 scripts/dev_build.py run|apk|ios --lab`
// builds and installs it (never uninstalling).
//
// Build the bundle first (local only; real photo derivatives are never committed):
//
//   KRITZEL_STORY_BUNDLE=1 flutter test test/eval/story_player_bundle_test.dart
//
// iOS simulator (it reads the host folder):
//
//   flutter run --flavor lab -t tool/story_player_main.dart -d <simulator> \
//     --dart-define=STORY_PLAYER_DIR=$PWD/build/eval/story-player
//
// Android emulator or phone, iPhone or iPad: without STORY_PLAYER_DIR it reads
// `story-player/` in the lab's documents folder; push the bundle there with
// `python3 scripts/push_test_pack.py --story-player --android <serial> | --ios-simulator <udid> |
// --ios-device <id>`. The labs work without a bundle (demo drawings and paper).
//
// "Copy into my stories" (the copy icon of a story, plan story-store, Decision 8) saves the story
// into the player's own story store (`stories.sqlite` in its documents folder). Since the lab has
// its own id that is the lab's store, not the app's: to get stories into the app, use the test
// pack (Settings → Developer → Load test stories, scripts/push_test_pack.py).

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/app/stage_wiring.dart' show stageSoundOverrides;
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_look.dart';
import 'package:kritzel_theater/features/theater/effects/domain/stage_detail.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import 'story_player/bundle.dart';
import 'story_player/effect_ids_lab.dart';
import 'story_player/effects_lab.dart';
import 'story_player/lighting_lab.dart';
import 'story_player/lights_bench.dart';
import 'story_player/looks_lab.dart';
import 'story_player/measure_all.dart';
import 'story_player/story_overlay.dart';

/// Plays the first story whose file path contains this text at once (for checks without a tap,
/// e.g. `kitchen-cake`).
const _playDefine = String.fromEnvironment('STORY_PLAYER_PLAY');

/// Opens the effects lab at once (`1`; also with EFFECTS_LAB_AUTO=bench or tour).
const _labDefine = String.fromEnvironment('STORY_PLAYER_LAB');
const _autoDefine = String.fromEnvironment('EFFECTS_LAB_AUTO');

/// Opens the lighting lab at once (`1`; also with LIGHTING_LAB_AUTO=bench, tour or motion).
const _lightingDefine = String.fromEnvironment('STORY_PLAYER_LIGHTING');
const _lightingAutoDefine = String.fromEnvironment('LIGHTING_LAB_AUTO');

/// Opens the looks lab at once (`1`; also with LOOKS_LAB_AUTO=bench, tour or answers).
const _looksDefine = String.fromEnvironment('STORY_PLAYER_LOOKS');
const _looksAutoDefine = String.fromEnvironment('LOOKS_LAB_AUTO');

/// Runs the lights' benchmark on the built stage at once (`1`; plan lights-and-toolkit), or the
/// effects of plan effects-round-2 there (`round2`), the shadows of plan shadows (`shadows`), or the
/// light sources of plan light-sources-and-shapes (`sources`: practicals, pitch black, stars), or
/// the effect looks of plan effect-looks (`materials`: fire, trails, lit paper, the cap
/// case) and the forms of every material of plan effect-forms (`forms1`, `forms2`).
const _lightsBenchDefine = String.fromEnvironment('STORY_PLAYER_LIGHTS_BENCH');

/// `bench-all` runs "Measure all" at once (plan tablet-effects).
const _kritzelLabDefine = String.fromEnvironment('KRITZEL_LAB');

/// The story format version from which the stage plays a story's effects itself (format v2,
/// plan script-format-change).
const _stagePlaysEffectsFrom = 2;

void main() {
  // Profile builds too: "Measure all" needs real frame times (plan tablet-effects).
  if (kReleaseMode) {
    throw StateError(
        'tool/story_player_main.dart is for debug and profile runs only.');
  }
  // The theater's sound port wired as the app wires it (`audio`'s voice of a show; ADR-0040).
  runApp(ProviderScope(
    overrides: stageSoundOverrides(),
    child: const MaterialApp(
      title: 'Story player (developer)',
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: _StoryList(),
    ),
  ));
}

/// One story of the bundle's index.
typedef _Entry = ({
  String file,
  String title,
  String language,
  String about,
  int effects,
  int wishes,
});

class _StoryList extends StatefulWidget {
  const _StoryList();

  @override
  State<_StoryList> createState() => _StoryListState();
}

class _StoryListState extends State<_StoryList> {
  Bundle? _bundle;
  String? _problem;
  String _filter = '';
  bool _withEffects = false;
  OverlayOptions _options = const OverlayOptions();

  /// The detail level a story plays at (plan lit-figures-and-shadows); null: measured.
  StageDetail? _detail;

  /// The app's own story store, opened on the first copy.
  DriftStoryLibrary? _myStories;

  @override
  void dispose() {
    _myStories?.close();
    super.dispose();
  }

  /// Saves [entry]'s story into the app's story store (the Stories tab lists it).
  Future<void> _copy(_Entry entry) async {
    final messenger = ScaffoldMessenger.of(context);
    final story = decodeStory(jsonDecode(
        File('${_bundle!.dir.path}/${entry.file}').readAsStringSync()));
    final library =
        _myStories ??= DriftStoryLibrary(StoriesDatabase.onDevice());
    try {
      await library.save(story);
      messenger.showSnackBar(
          SnackBar(content: Text('Copied into my stories: ${story.title}')));
    } on StoryNotSaved catch (e) {
      messenger.showSnackBar(SnackBar(
          content: Text('Not copied (invalid script): '
              '${e.issues.map((i) => i.kind.name).toSet().join(', ')}')));
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_kritzelLabDefine == 'bench-all') {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openMeasureAll());
    } else if (_lightsBenchDefine.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback(
          (_) => unawaited(Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => LightsBench(
                  round2: _lightsBenchDefine == 'round2',
                  shadows: _lightsBenchDefine == 'shadows',
                  sources: _lightsBenchDefine == 'sources',
                  materials: _lightsBenchDefine == 'materials',
                  forms: switch (_lightsBenchDefine) {
                    'forms1' => 1,
                    'forms2' => 2,
                    _ => null,
                  })))));
    } else if (_labDefine.isNotEmpty || _autoDefine.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openLab());
    } else if (_lightingDefine.isNotEmpty || _lightingAutoDefine.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openLighting());
    } else if (_looksDefine.isNotEmpty || _looksAutoDefine.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openLooks());
    }
    final (bundle, dir) = await Bundle.load();
    if (bundle == null) {
      setState(() => _problem = 'No bundle in ${dir.path} (index.json missing). '
          'See docs/evaluations/story-generation.md, "How to watch the stories". '
          'The effects lab (flask above) works without one.');
      return;
    }
    setState(() => _bundle = bundle);
    if (_playDefine.isNotEmpty) {
      final entry =
          _entries.where((e) => e.file.contains(_playDefine)).firstOrNull;
      if (entry != null) await _play(entry);
    }
  }

  List<_Entry> get _entries => [
        for (final s
            in (_bundle?.index['stories'] as List? ?? const []).cast<Map>())
          (
            file: s['file'] as String,
            title: s['title'] as String,
            language: s['language'] as String,
            about: (s['tags'] as List)
                .map((t) => '$t'.split(':').skip(1).join(':'))
                .join(' · '),
            effects: (s['effects'] as int?) ?? 0,
            wishes: (s['wishes'] as int?) ?? 0,
          ),
      ];

  void _openLighting() => unawaited(Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const LightingLab())));

  void _openLooks() => unawaited(Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const LooksLab())));

  void _openSources() => unawaited(Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SourcesTour(detail: _detail))));

  void _openMeasureAll() => unawaited(Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => MeasureAll(bundle: _bundle))));

  void _openEffectIds() => unawaited(Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const EffectIdsLab())));

  void _openLab() => unawaited(Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => EffectsLab(bundle: _bundle))));

  Future<void> _play(_Entry entry) async {
    final bundle = _bundle!;
    final json =
        jsonDecode(File('${bundle.dir.path}/${entry.file}').readAsStringSync())
            as Map;
    final story = decodeStory(json);
    final validation = validateScript((story.content as ScriptedStory).script);
    if (validation is! ValidScript) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Invalid script: ${entry.file}')));
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => StoryWithEffects(
        bundle: bundle,
        scenes: bundle.effects(entry.file),
        options: _options,
        // Format v2 holds the effect steps: the stage plays them and ends them at each scene
        // change; the overlay over it only labels what the stage can't play (the wishes).
        playEffects: ((json['version'] as num?) ?? 1) < _stagePlaysEffectsFrom,
        theater: (onProbe) => TheaterScreen(
          script: validation,
          language: entry.language == 'de' ? 'de-DE' : 'en-US',
          images: bundle.images,
          // The story's own audience: the stage as it was written for.
          audience: story.audience,
          detail: _detail,
          onProbe: onProbe,
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final words = _filter.toLowerCase().split(' ').where((w) => w.isNotEmpty);
    final entries = [
      for (final e in _entries)
        if (words.every((w) =>
                '${e.title} ${e.about} ${e.file}'.toLowerCase().contains(w)) &&
            (!_withEffects || e.effects + e.wishes > 0))
          e,
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text('Generated stories (${entries.length})'),
        actions: [
          IconButton(
            key: const ValueKey('openLab'),
            tooltip: 'Effects lab',
            onPressed: _openLab,
            icon: const Icon(Icons.science),
          ),
          IconButton(
            key: const ValueKey('openEffectIds'),
            tooltip: 'Effect ids',
            onPressed: _openEffectIds,
            icon: const Icon(Icons.auto_fix_high),
          ),
          IconButton(
            key: const ValueKey('openLighting'),
            tooltip: 'Lighting lab',
            onPressed: _openLighting,
            icon: const Icon(Icons.lightbulb_outline),
          ),
          IconButton(
            key: const ValueKey('openSources'),
            tooltip: 'Light sources',
            onPressed: _openSources,
            icon: const Icon(Icons.wb_incandescent_outlined),
          ),
          IconButton(
            key: const ValueKey('openLooks'),
            tooltip: 'Looks lab',
            onPressed: _openLooks,
            icon: const Icon(Icons.palette_outlined),
          ),
          IconButton(
            key: const ValueKey('openMeasureAll'),
            tooltip: 'Measure all',
            onPressed: _openMeasureAll,
            icon: const Icon(Icons.speed),
          ),
          // `-1` stands for "measured": a menu item whose value is null counts as a cancel.
          PopupMenuButton<int>(
            key: const ValueKey('detailLevel'),
            tooltip: 'Detail level: ${_detail?.name ?? 'measured'}',
            icon: const Icon(Icons.tune),
            onSelected: (i) =>
                setState(() => _detail = i < 0 ? null : StageDetail.values[i]),
            itemBuilder: (_) => [
              CheckedPopupMenuItem(
                value: -1,
                checked: _detail == null,
                child: const Text('Detail: measured on this device'),
              ),
              for (final level in StageDetail.values)
                CheckedPopupMenuItem(
                  value: level.index,
                  checked: _detail == level,
                  child: Text('Detail: ${level.name}'),
                ),
            ],
          ),
          PopupMenuButton<OverlayOptions>(
            key: const ValueKey('overlayOptions'),
            tooltip: 'Story overlay',
            icon: const Icon(Icons.auto_awesome),
            onSelected: (o) => setState(() => _options = o),
            itemBuilder: (_) => [
              for (final mood in EffectMood.values)
                CheckedPopupMenuItem(
                  value: OverlayOptions(mood: mood, wishes: _options.wishes),
                  checked: _options.mood == mood,
                  child: Text(mood.name),
                ),
              CheckedPopupMenuItem(
                value: OverlayOptions(
                    mood: _options.mood, wishes: !_options.wishes),
                checked: _options.wishes,
                child: const Text('Stage wishes too (format v2: label only)'),
              ),
            ],
          ),
        ],
      ),
      body: _problem != null
          ? Padding(padding: const EdgeInsets.all(24), child: Text(_problem!))
          : Column(children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('storyFilter'),
                      decoration: const InputDecoration(
                          labelText: 'Filter (model, flow, prompt, title)'),
                      onChanged: (v) => setState(() => _filter = v),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilterChip(
                    key: const ValueKey('withEffects'),
                    label: const Text('With effects'),
                    selected: _withEffects,
                    onSelected: (v) => setState(() => _withEffects = v),
                  ),
                ]),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: entries.length,
                  itemBuilder: (context, i) => ListTile(
                    key: ValueKey('story-${entries[i].file}'),
                    title: Text(entries[i].title),
                    subtitle: Text([
                      entries[i].about,
                      if (entries[i].effects > 0)
                        '${entries[i].effects} effects',
                      if (entries[i].wishes > 0) '${entries[i].wishes} wishes',
                    ].join(' · ')),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                        key: ValueKey('copyStory-${entries[i].file}'),
                        tooltip: 'Copy into my stories',
                        icon: const Icon(Icons.library_add),
                        onPressed: () => _copy(entries[i]),
                      ),
                      const Icon(Icons.play_arrow),
                    ]),
                    onTap: () => _play(entries[i]),
                  ),
                ),
              ),
            ]),
    );
  }
}
