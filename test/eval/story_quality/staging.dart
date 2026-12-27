// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories.dart';

import '../../features/stories/writing/look_vocabulary_fixture.dart'
    show shippedLookCatalog, shippedLookChoices;
import 'signals.dart';
import 'story_text.dart';

// The story-quality harness's staging screen (plan quality-harness, T1; revision 2: the owner's
// change of 2026-12-26, stage use is measured from round 0 on): how a finished script uses the
// stage, from code alone, against the theater's vocabulary as it is on `main` when the round
// runs. It counts; whether the stage supports the story or only decorates it is the panel's
// staging question (`rubric.dart`).

/// The theater's shipped effect definitions (`assets/theater/looks/effects.json`).
EffectVocabulary shippedEffects() => shippedLookCatalog.writerEffects;

/// The theater's shipped looks, by axis.
LookChoices shippedLooks() => shippedLookChoices;

/// The effect categories whose stage effects change the light: a light, a change of light, a
/// steady time, a dark room.
const lightCategories = {'light', 'transition', 'time', 'dark'};

/// The weathers a scene has without the writer choosing one, never counted as weather the
/// writer set (plan round-1-variants, 2026-12-26): `neutral`, and `clear`, the default of a
/// scene without a look once "Lights & stage" plan 2 is merged (`SceneLook()` then plays a
/// clear day at noon). A script does not say whether its writer wrote `clear` or left the
/// weather out, so a clear day counts as not set either way: signal 1 counts the scenes whose
/// weather or time differs from a plain clear day. Round 0's numbers were counted with
/// `neutral` alone (every scene named a weather, 131 of 149 stories `clear`: the signal stood
/// at 1.0 and said nothing); round 1 counts its baseline again with this rule.
const unsetWeathers = {'neutral', 'clear'};

/// A repeat smell needs at least this many scenes ("in every scene") …
const smellMinScenes = 3;

/// … or at least this many effects ("more than half of a story's effects"): with one or two
/// effects one of them is always at least half.
const smellMinEffects = 3;

/// How one story uses the stage.
final class StoryStaging {
  StoryStaging({
    required this.id,
    required this.scenes,
    required this.scenesWithWeather,
    required this.scenesWithTime,
    required this.scenesWithWeatherOrTime,
    required this.weathers,
    required this.times,
    required this.lookSteps,
    required this.lightSteps,
    required this.lightEffects,
    required this.effects,
    required this.inEveryScene,
    required this.overHalf,
    required this.lines,
    required this.linesWithAction,
    required this.unknownIds,
    required this.unreadWords,
  });

  final String id;
  final int scenes;

  /// Scenes whose own look has a weather the writer set (none of [unsetWeathers], nor the
  /// default of a scene without a look), a time other than `day`, either.
  final int scenesWithWeather, scenesWithTime, scenesWithWeatherOrTime;

  /// The different weathers and times of the scenes' own looks (the defaults left out).
  final Set<String> weathers, times;

  /// Look steps inside a scene that change something.
  final int lookSteps;

  /// Glow, focus, light and wash steps inside a scene.
  final int lightSteps;

  /// Stage effects of the [lightCategories] inside a scene.
  final int lightEffects;

  /// The stage and figure effects used, by the id that plays (the definition a written id
  /// resolves to; an id nothing resolves as written) → how often.
  final Map<String, int> effects;

  /// The effects used in every scene of a story with at least [smellMinScenes] scenes.
  final List<String> inEveryScene;

  /// The effect that makes up more than half of a story's effects (at least
  /// [smellMinEffects]); null for none.
  final String? overHalf;

  final int lines, linesWithAction;

  /// Effect ids of an unknown category and look ids their axis doesn't hold, as written.
  final List<String> unknownIds;

  /// Words of an effect the definitions couldn't read (the AI wishes' effect words).
  final List<String> unreadWords;

  /// Light changes that follow the plot: steps inside a scene, apart from the scene's own look.
  int get lightChanges => lookSteps + lightSteps + lightEffects;
  int get distinctEffects => effects.length;
  int get effectUses => effects.values.fold(0, (a, b) => a + b);
  bool get repeatSmell => inEveryScene.isNotEmpty || overHalf != null;
  double get actionShare => lines == 0 ? 0 : linesWithAction / lines;

  /// The effects by category (an id's first segment) → uses.
  Map<String, int> get byCategory {
    final out = <String, int>{};
    for (final MapEntry(key: id, value: n) in effects.entries) {
      final category = id.split(':').first;
      out[category] = (out[category] ?? 0) + n;
    }
    return out;
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'scenes': scenes,
        'scenesWithWeather': scenesWithWeather,
        'scenesWithTime': scenesWithTime,
        'weathers': weathers.toList()..sort(),
        'times': times.toList()..sort(),
        'lookSteps': lookSteps,
        'lightSteps': lightSteps,
        'lightEffects': lightEffects,
        'effects': {
          for (final key in effects.keys.toList()..sort()) key: effects[key],
        },
        'inEveryScene': inEveryScene,
        'overHalf': overHalf,
        'unknownIds': unknownIds,
        'unreadWords': unreadWords,
      };
}

/// How [story] uses the stage, read with the theater's [effects] and [looks] (default: the
/// shipped ones).
StoryStaging stagingOf(StoryFile story,
    {EffectVocabulary? effects, LookChoices? looks}) {
  final vocabulary = effects ?? shippedEffects();
  final script = story.script;
  final used = <String, int>{};
  final perScene = <Set<String>>[];
  final unknown = <String>[];
  final unread = <String>[];
  var lookSteps = 0, lightSteps = 0, lightEffects = 0;

  String played(EffectId id, EffectSettings settings, Set<String> scene) {
    final resolved = resolveEffect(id.id, vocabulary);
    final name = resolved?.entry?.id.id ?? id.id;
    if (resolved == null || !resolved.plays) {
      unknown.add(id.id);
    } else {
      unread.addAll(resolved.unknownTail);
    }
    if (settings.word(EffectSettings.more) case final more?) unread.add(more);
    used[name] = (used[name] ?? 0) + 1;
    scene.add(name);
    return name;
  }

  void walk(List<TimelineStep> steps, Set<String> scene) {
    for (final step in steps) {
      switch (step) {
        case StageEffectStep(:final effect, :final settings):
          final name = played(effect, settings, scene);
          if (lightCategories.contains(name.split(':').first)) lightEffects++;
        case FigureEffectStep(:final effect, :final settings):
          played(effect, settings, scene);
        case LookStep():
          if (step.changesSomething) lookSteps++;
        case GlowStep() || FocusStep() || LightStep() || WashStep():
          lightSteps++;
        case TogetherStep(:final steps):
          walk(steps, scene);
        default:
      }
    }
  }

  final defaultWeather = SceneLook().weather;
  final weathers = <String>{}, times = <String>{};
  var withWeather = 0, withTime = 0, withEither = 0;
  for (final scene in script.scenes) {
    final weather = !unsetWeathers.contains(scene.look.weather.id) &&
        scene.look.weather != defaultWeather;
    final time = scene.look.time != LookIds.day;
    if (weather) {
      withWeather++;
      weathers.add(scene.look.weather.id);
    }
    if (time) {
      withTime++;
      times.add(scene.look.time.id);
    }
    if (weather || time) withEither++;
    final ids = <String>{};
    walk(scene.travel?.during ?? const [], ids);
    walk(scene.timeline, ids);
    perScene.add(ids);
  }
  for (final id in unknownLookIds(script, looks ?? shippedLooks())) {
    unknown.add(id.id.id);
  }
  final uses = used.values.fold(0, (a, b) => a + b);
  final signals = signalsOf(story);
  return StoryStaging(
    id: story.id,
    scenes: script.scenes.length,
    scenesWithWeather: withWeather,
    scenesWithTime: withTime,
    scenesWithWeatherOrTime: withEither,
    weathers: weathers,
    times: times,
    lookSteps: lookSteps,
    lightSteps: lightSteps,
    lightEffects: lightEffects,
    effects: used,
    inEveryScene: [
      if (perScene.length >= smellMinScenes)
        ...perScene.first.where((id) => perScene.every((s) => s.contains(id))),
    ]..sort(),
    overHalf: uses < smellMinEffects
        ? null
        : used.entries.where((e) => e.value * 2 > uses).firstOrNull?.key,
    lines: signals.lines,
    linesWithAction: signals.linesWithAction,
    unknownIds: unknown,
    unreadWords: unread,
  );
}

/// The staging signals a round compares: six numbers per set of stories, and what stands
/// behind them.
final class StagingSignals {
  StagingSignals(List<StoryStaging> stories)
      : stories = List.unmodifiable(stories);

  final List<StoryStaging> stories;

  int get _scenes => stories.fold(0, (n, s) => n + s.scenes);
  double _perStory(num Function(StoryStaging) of) => stories.isEmpty
      ? 0
      : stories.fold<double>(0, (n, s) => n + of(s)) / stories.length;

  /// 1. The share of scenes with a weather or a time of day other than the default.
  double get scenesWithWeatherOrTime => _scenes == 0
      ? 0
      : stories.fold(0, (n, s) => n + s.scenesWithWeatherOrTime) / _scenes;

  /// 2. Light changes that follow the plot, per story.
  double get lightChangesPerStory => _perStory((s) => s.lightChanges);

  /// 3. Different effects per story.
  double get distinctEffectsPerStory => _perStory((s) => s.distinctEffects);

  /// 4. The share of stories without a repeat smell.
  double get withoutRepeatSmell => _perStory((s) => s.repeatSmell ? 0 : 1);

  /// 5. The share of lines with a stage action within one step (the mean of the stories').
  double get linesWithAction => _perStory((s) => s.actionShare);

  /// 6. The share of stories with no unknown id.
  double get withoutUnknownId => _perStory((s) => s.unknownIds.isEmpty ? 1 : 0);

  /// Props and pieces: the vocabulary has none before plan B "Effect pieces and props".
  static const propsAndPieces = 'not yet';

  /// Every effect of the set → in how many stories, how many uses.
  Map<String, ({int stories, int uses})> get effects {
    final out = <String, ({int stories, int uses})>{};
    for (final s in stories) {
      for (final MapEntry(key: id, value: n) in s.effects.entries) {
        final had = out[id] ?? (stories: 0, uses: 0);
        out[id] = (stories: had.stories + 1, uses: had.uses + n);
      }
    }
    return out;
  }

  /// Each value of [of] → in how many stories.
  Map<String, int> _counts(Set<String> Function(StoryStaging) of) {
    final out = <String, int>{};
    for (final s in stories) {
      for (final value in of(s)) {
        out[value] = (out[value] ?? 0) + 1;
      }
    }
    return {for (final key in out.keys.toList()..sort()) key: out[key]!};
  }

  Map<String, Object?> toJson() => {
        'stories': stories.length,
        'scenes': _scenes,
        'scenesWithWeatherOrTime': _r(scenesWithWeatherOrTime),
        'lightChangesPerStory': _r(lightChangesPerStory),
        'distinctEffectsPerStory': _r(distinctEffectsPerStory),
        'withoutRepeatSmell': _r(withoutRepeatSmell),
        'linesWithAction': _r(linesWithAction),
        'withoutUnknownId': _r(withoutUnknownId),
        'propsAndPieces': propsAndPieces,
        'storiesWithWeather':
            stories.where((s) => s.scenesWithWeather > 0).length,
        'storiesWithTime': stories.where((s) => s.scenesWithTime > 0).length,
        'storiesWithEffects': stories.where((s) => s.effects.isNotEmpty).length,
        'storiesWithLightChanges':
            stories.where((s) => s.lightChanges > 0).length,
        'medianEffectUses': median(stories.map((s) => s.effectUses)),
        'weathersPerStory': _r(_perStory((s) => s.weathers.length)),
        'timesPerStory': _r(_perStory((s) => s.times.length)),
        'weathers': _counts((s) => s.weathers),
        'times': _counts((s) => s.times),
        'effects': {
          for (final e
              in effects.entries.toList()
                ..sort((a, b) => a.key.compareTo(b.key)))
            e.key: {'stories': e.value.stories, 'uses': e.value.uses},
        },
      };
}

double _r(double value) => double.parse(value.toStringAsFixed(3));
