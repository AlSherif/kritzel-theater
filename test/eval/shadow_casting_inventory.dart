// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart'
    show decodeStory;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects_model.dart'
    show
        CastLight,
        CastLightKind,
        CasterView,
        ShadowCaster,
        ShadowTuning,
        castLight,
        castShadowOf,
        mildSunOf;

// How the default cast shadows would show on written stories (plan shadows, T6; 0 USD, no
// request): per scene, which level the stage's default gives (real, mild, none) and by which
// signal (the low sun, the moon, a beam, a light effect with a placed source; a sun light effect,
// sunny weather, a clear sky alone: plan lights-quick-wins, in place of the corner sun), with
// T1's rule (`castShadowOf`) over the lights the scene's look and steps give, for a figure in
// the middle of the stage. The drawings' own lights are not in a script: a drawn lamp in a dark scene and a drawn sun in a day scene count apart,
// as "if the drawing has one". Also the shadow ids and the shadow stage wishes written.
//
// Three sets: the sample pack 2 stories, the test stories (both committed, made-up drawings) and
// plan effects-round-2's round-3 and round-4 scripts (written on the owner's real drawings; in
// the local `../kritzel-theater-evaldata/`, skipped when absent). Counts go to
// `build/shadow_inventory/`; only counts are committed (`docs/evaluations/effect-words.md`).

/// The signals a scene may have.
enum ShadowSignal {
  lowSun,
  moon,
  beam,
  placedLight,
  sunEffect,
  sunnyWeather,
  clearSky,
}

/// The stories of the sample pack 2 (its manifest's list), read in the storage format.
List<StoryScript> samplePackScripts(String samplesDir) {
  final manifest =
      jsonDecode(File('$samplesDir/manifest.json').readAsStringSync())
          as Map<String, Object?>;
  return [
    for (final id in (manifest['stories']! as List).cast<String>())
      _scriptOf(File('$samplesDir/stories/$id.story.json')),
  ].whereType<StoryScript>().toList();
}

/// Every `*.story.json` under [dir] (recursively), read in the storage format; none when it
/// doesn't exist.
List<StoryScript> storyScriptsIn(String dir) {
  final root = Directory(dir);
  if (!root.existsSync()) return const [];
  final files = root
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.story.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  return [for (final f in files) _scriptOf(f)]
      .whereType<StoryScript>()
      .toList();
}

StoryScript? _scriptOf(File file) {
  try {
    final story = decodeStory(jsonDecode(file.readAsStringSync()));
    final content = story.content;
    return content is ScriptedStory ? content.script : null;
  } on Object {
    return null;
  }
}

/// The weathers' sun glow (`weathers.json`; 1 where none is given).
Map<String, double> weatherSunGlows(String looksDir) {
  final json = jsonDecode(File('$looksDir/weathers.json').readAsStringSync())
      as Map<String, Object?>;
  return {
    for (final d in (json['definitions']! as List).cast<Map<String, Object?>>())
      d['id']! as String: (d['sunGlow'] as num?)?.toDouble() ?? 1,
  };
}

List<TimelineStep> _flat(List<TimelineStep> steps) => [
      for (final s in steps)
        if (s is TogetherStep) ..._flat(s.steps) else s,
    ];

/// The time a state effect id sets (`time:evening` → sunset …); null for another id.
String? _stateTime(EffectId id) => switch (id.id) {
      'time:day' => 'day',
      'time:morning' => 'sunrise',
      'time:evening' => 'sunset',
      'time:night' || 'dark:night' => 'night',
      'time:moonlit-night' => 'moonlitNight',
      'dark:room' => 'darkRoom',
      'transition:sunset' => 'sunset',
      'transition:sunrise' => 'sunrise',
      'transition:day-to-night' => 'night',
      'transition:night-to-day' => 'day',
      'transition:lights-out' => 'darkRoom',
      _ => null,
    };

/// The counts for [scripts]: `stories`, `scenes`, `level/<real|mild|none>`,
/// `signal/<signal>`, `mild by a clear sky alone`, `dark scenes (a drawn lamp would cast)`,
/// `day scenes without a real shadow (a drawn sun would give mild ones)`, `shadow ids/<id>`,
/// `shadow wishes`.
Map<String, int> countShadows(Iterable<StoryScript> scripts,
    {required Map<String, double> sunGlow}) {
  final counts = <String, int>{};
  void count(String key) => counts.update(key, (n) => n + 1, ifAbsent: () => 1);
  for (final script in scripts) {
    count('stories');
    for (final scene in script.scenes) {
      count('scenes');
      final steps = _flat(scene.timeline);
      final times = <String>{scene.look.time.id};
      final weathers = <String>{scene.look.weather.id};
      final signals = <ShadowSignal>{};
      for (final step in steps) {
        switch (step) {
          case LookStep(:final time, :final weather):
            if (time != null) times.add(time.id);
            if (weather != null) weathers.add(weather.id);
          case LightStep():
            signals.add(ShadowSignal.beam);
          case StageEffectStep(:final effect, :final source, :final at):
            if (_stateTime(effect) case final t?) times.add(t);
            if (effect.category == 'shadow') count('shadow ids/${effect.id}');
            if (effect.category != 'light') break;
            final ambient =
                source == null && at == null || source is AmbientSource;
            if (ambient) {
              if (effect.startsWith(const EffectId('light:sun'))) {
                signals.add(ShadowSignal.sunEffect);
              }
            } else if (step.settings.word('shape') == 'beam') {
              signals.add(ShadowSignal.beam);
            } else {
              signals.add(ShadowSignal.placedLight);
            }
          default:
            break;
        }
      }
      if (times.contains('sunrise') || times.contains('sunset')) {
        signals.add(ShadowSignal.lowSun);
      }
      if (times.contains('moonlitNight')) signals.add(ShadowSignal.moon);
      final day = times.contains('day');
      if (day && weathers.contains('sunny')) {
        signals.add(ShadowSignal.sunnyWeather);
      }
      if (day &&
          weathers
              .any((w) => (sunGlow[w] ?? 1) >= ShadowTuning.minClearSkyGlow)) {
        signals.add(ShadowSignal.clearSky);
      }
      for (final s in signals) {
        count('signal/${s.name}');
      }
      final lights = <CastLight>[
        if (signals.contains(ShadowSignal.lowSun))
          castLight(CastLightKind.lowSun, x: 1488, y: 315, strength: 0.6),
        if (signals.contains(ShadowSignal.moon))
          castLight(CastLightKind.moon, x: 1400, y: 120, strength: 0.5),
        if (signals.contains(ShadowSignal.beam))
          castLight(CastLightKind.beam, x: 800, y: 0, strength: 0.8),
        if (signals.contains(ShadowSignal.placedLight))
          castLight(CastLightKind.point, x: 700, y: 500, strength: 0.66),
        if (mildSunOf((
          drawnSun: false,
          clearSky: signals.contains(ShadowSignal.clearSky),
          sunEffect: signals.contains(ShadowSignal.sunEffect),
          sunnyWeather: signals.contains(ShadowSignal.sunnyWeather),
        ))
            case final sun?)
          sun,
      ];
      const ShadowCaster middle = (
        role: 'figure',
        footX: 800,
        footY: 765,
        width: 180,
        height: 315,
        lift: 0,
        view: CasterView.side,
        castsNone: false,
      );
      final shadow = castShadowOf(middle, lights);
      final level = shadow == null
          ? 'none'
          : shadow.mild
              ? 'mild'
              : 'real';
      count('level/$level');
      if (level == 'mild' &&
          !signals.contains(ShadowSignal.sunEffect) &&
          !signals.contains(ShadowSignal.sunnyWeather)) {
        count('mild by a clear sky alone');
      }
      final dark = times
          .any((t) => const {'night', 'moonlitNight', 'darkRoom'}.contains(t));
      if (dark) count('dark scenes (a drawn lamp would cast)');
      if (day && level != 'real') {
        count(
            'day scenes without a real shadow (a drawn sun would give mild ones)');
      }
      final wish = scene.stageWish?.toLowerCase() ?? '';
      if (wish.contains('shadow') || wish.contains('schatten')) {
        count('shadow wishes');
      }
    }
  }
  return Map.fromEntries(
      counts.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
}

/// Counts the three sets and writes them to [outDir]; returns the counts by set.
Map<String, Map<String, int>> writeShadowInventory(
    {required String samplesDir,
    required String testStoriesDir,
    required String evalDataDir,
    required String looksDir,
    required String outDir}) {
  final sunGlow = weatherSunGlows(looksDir);
  final sets = <String, Map<String, int>>{
    'sample pack 2':
        countShadows(samplePackScripts(samplesDir), sunGlow: sunGlow),
    'test stories':
        countShadows(storyScriptsIn(testStoriesDir), sunGlow: sunGlow),
    for (final round in ['round-3', 'round-4'])
      'effects-round-2 $round': countShadows(
          storyScriptsIn('$evalDataDir/effects-round-2/$round'),
          sunGlow: sunGlow),
  };
  Directory(outDir).createSync(recursive: true);
  File('$outDir/shadow_inventory.json')
      .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(sets));
  return sets;
}
