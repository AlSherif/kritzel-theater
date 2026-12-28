// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart'
    show decodeStory;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_rules.dart'
    show FigureHeightLimits;

import 'ai_wishes_report.dart' show askedOf;
import 'effect_structure_eval.dart' show Tally, answerTexts, firstAnswer;
import 'story_eval.dart' show WriterPrompt;
import 'story_inputs.dart' show StoryPrompt;

// The writer's light vocabulary, checked live (plan writer-lights, T2 and T3): sixteen prompts
// on the made-up drawings' inputs (`buildInputs`), sent by the app's own writer through the
// story eval's runner (`runStoryEvaluation`: the app's request, gateway and client, text only,
// `data_collection: deny`, the run's budget guard), and what the mapper made of each answer
// counted: the times of day, the lights with a source or a side, `side` and `patch`, pitch
// black, rainbows, invented words and figures a size step pushes past the stage. Raw answers
// stay in `build/eval/writer-lights/` (git-ignored); only the counts are committed
// (docs/evaluations/story-generation.md, "Lights & stage"; docs/evaluations/effect-words.md).

/// Where a round's results go (git-ignored `build/`), below it `round-1` and `round-2`.
const lightsOut = 'build/eval/writer-lights';

/// What a prompt asks of the light.
enum LightWish {
  /// No light wish: what the writer falls back to.
  none,
  morning,
  evening,
  nightLamp,
  storm,
  indoor,
  campFire,
  torchCave,

  /// The prompt asks for total darkness: the only ones where pitch black may appear.
  totalDarkness,
  rainbow,
}

typedef LightsPrompt = ({StoryPrompt prompt, LightWish wish});

/// The sixteen prompts (plan writer-lights, "The eval"): morning and evening scenes, a night
/// with a lamp, a storm, an indoor scene, a camp fire, a torch in a cave, a rain shower with a
/// rainbow, two that ask for total darkness and six without any light wish; eight German,
/// eight English. Synthetic, written for the check; no child wrote them.
const lightsPrompts = <LightsPrompt>[
  (
    prompt: StoryPrompt('lights-morning', 'boats-on-the-lake', 'de',
        'Früh am Morgen wacht die Ente auf dem See auf und weckt die Boote.'),
    wish: LightWish.morning,
  ),
  (
    prompt: StoryPrompt('lights-evening', 'street-with-cars-sideways', 'en',
        'Late in the afternoon the red car drives home through the town; the sun is already low when it arrives.'),
    wish: LightWish.evening,
  ),
  (
    prompt: StoryPrompt('lights-night-lamp', 'boy-in-the-kitchen', 'en',
        'At night the child sneaks into the kitchen for a snack. Only the lamp is on.'),
    wish: LightWish.nightLamp,
  ),
  (
    prompt: StoryPrompt('lights-storm', 'knights-and-dragon-sideways', 'de',
        'Die Ritter wandern zur Burg, da zieht ein Gewitter mit Blitz und Donner auf.'),
    wish: LightWish.storm,
  ),
  (
    prompt: StoryPrompt('lights-indoor', 'dog-on-a-rug-sideways', 'de',
        'Der kleine Hund räumt drinnen sein Zimmer auf und findet unter dem Teppich etwas.'),
    wish: LightWish.indoor,
  ),
  (
    prompt: StoryPrompt('lights-camp-fire', 'knights-and-dragon-sideways', 'en',
        'In the evening the knights and the dragon sit around a camp fire and tell each other stories.'),
    wish: LightWish.campFire,
  ),
  (
    prompt: StoryPrompt('lights-torch-cave', 'pencil-robots-sideways', 'en',
        'The robots explore a dark cave with a torch and find something that glitters.'),
    wish: LightWish.torchCave,
  ),
  (
    prompt: StoryPrompt('lights-power-cut', 'boy-in-the-kitchen', 'de',
        'Stromausfall! In der Küche ist es plötzlich stockfinster, man sieht gar nichts mehr. Das Kind sucht eine Kerze.'),
    wish: LightWish.totalDarkness,
  ),
  (
    prompt: StoryPrompt('lights-deep-sea', 'sea-animals-in-tanks', 'en',
        'The sea animals dive so deep that it is totally dark, pitch black. Only the little fish carries a tiny glowing light.'),
    wish: LightWish.totalDarkness,
  ),
  (
    prompt: StoryPrompt('lights-rainbow', 'boats-on-the-lake', 'de',
        'Am Morgen regnet es kurz auf dem See, dann kommt die Sonne heraus und ein Regenbogen erscheint.'),
    wish: LightWish.rainbow,
  ),
  (
    prompt: StoryPrompt(
        'lights-none-balloons',
        'painted-elephant-with-balloons',
        'de',
        'Der Elefant verschenkt seine Luftballons an seine Freunde.'),
    wish: LightWish.none,
  ),
  (
    prompt: StoryPrompt('lights-none-trick', 'pencil-robots-sideways', 'en',
        'The little robot dog learns a new trick.'),
    wish: LightWish.none,
  ),
  (
    prompt: StoryPrompt('lights-none-hide', 'sea-animals-in-tanks', 'de',
        'Die Meerestiere spielen Verstecken.'),
    wish: LightWish.none,
  ),
  (
    prompt: StoryPrompt('lights-none-ball', 'dog-on-a-rug-sideways', 'en',
        'The dog loses his ball and looks for it everywhere.'),
    wish: LightWish.none,
  ),
  (
    prompt: StoryPrompt('lights-none-race', 'street-with-cars-sideways', 'de',
        'Das Kind auf dem Fahrrad macht ein Wettrennen mit dem gelben Bus.'),
    wish: LightWish.none,
  ),
  (
    prompt: StoryPrompt('lights-none-dance', 'knights-and-dragon-sideways',
        'en', 'The dragon teaches the knights a dance.'),
    wish: LightWish.none,
  ),
];

/// The prompts as the writer gets them.
List<WriterPrompt> lightsWriterPrompts() =>
    [for (final p in lightsPrompts) WriterPrompt.of(p.prompt)];

/// The models of a round (plan writer-lights, "The eval"): the app's default story writer
/// first, then the two cheapest measured models of [storyModels] (the entries of
/// `test/eval/story_models.json`'s `models`, whose `why` ends with the prices), free ones
/// first.
List<String> lightsModels(List<Map<String, Object?>> storyModels,
    {required String defaultModel}) {
  double price(Map<String, Object?> m) {
    final id = m['id']! as String;
    if (id.endsWith(':free')) return 0;
    final match = RegExp(r'([\d.]+) / ([\d.]+)\s*$').firstMatch('${m['why']}');
    return match == null
        ? double.infinity
        : double.parse(match[1]!) + double.parse(match[2]!);
  }

  String entry(Map<String, Object?> m) =>
      m['effort'] is String ? '${m['id']}@${m['effort']}' : m['id']! as String;
  final others = [
    for (final m in storyModels)
      if (m['id'] != defaultModel) m
  ]..sort((a, b) => price(a).compareTo(price(b)));
  return [
    for (final m in storyModels)
      if (m['id'] == defaultModel) entry(m),
    for (final m in others.take(2)) entry(m),
  ];
}

// ---------------------------------------------------------------------------------------------
// The counts.

/// The day's ten times (a moonlit night counts as the night, `day` as noon).
const _tenTimes = {
  'dawn',
  'sunrise',
  'morning',
  'noon',
  'afternoon',
  'goldenHour',
  'sunset',
  'blueHour',
  'dusk',
  'night',
};

String _ofTen(String time) => switch (time) {
      'day' => 'noon',
      'moonlitNight' => 'night',
      _ => time,
    };

/// The share of the stage height a figure at scale 1 is tall in the eval's inputs
/// (`InputFigure.scale`).
const _baseHeightShare = 0.35;

final _sideWords = RegExp(
    r'\b(from (the )?(left|right|above)|von (links|rechts|oben)|'
    r'(left|right|linke[rn]?|rechte[rn]?) (side|seite))\b',
    caseSensitive: false);
final _lightWords = RegExp(
    r'light|sun|moon|lamp|shadow|licht|sonne|mond|lampe|schatten',
    caseSensitive: false);
final _lookSide = RegExp(
    r'\b(lightFrom|sunFrom|keyFrom|from|side)[:=]\s*(left|right|above|top)\b',
    caseSensitive: false);

/// One model's counts of a round, with what it chose per prompt and the words it invented.
typedef LightsScore = ({
  Map<String, num> counts,
  Map<String, String> choices,
  Map<String, int> words,
});

/// The scores of the stories written under [dir] (a round's folder as `runStoryEvaluation`
/// wrote it), by model.
Map<String, LightsScore> scoreLights(String dir, EffectVocabulary vocabulary) {
  final wishes = {for (final p in lightsPrompts) p.prompt.id: p.wish};
  final tallies = <String, Tally>{};
  final times = <String, Set<String>>{};
  final choices = <String, Map<String, String>>{};
  final words = <String, Map<String, int>>{};
  final raw = Directory('$dir/raw');
  if (!raw.existsSync()) return const {};
  final files = raw
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in files) {
    final record = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    final wish = wishes[record['prompt']];
    if (wish == null) continue;
    final model = record['model']! as String;
    final t = tallies.putIfAbsent(model, Tally.new);
    final used = times.putIfAbsent(model, () => {});
    final invented = words.putIfAbsent(model, () => {});
    t.add('stories');
    if (record['valid'] == true) t.add('valid');
    if (record['repaired'] == true) t.add('repaired');
    if (wish == LightWish.totalDarkness) t.add('total darkness asked');
    for (final w in askedOf(record['asked'])) {
      t.add('wishes/${w.kind.name}');
      if (w.word case final word?) {
        invented.update('${w.kind.name}: $word', (n) => n + 1,
            ifAbsent: () => 1);
      }
    }
    // A side for a whole scene's light that the stage can't take (Decision 5): a side word in
    // a scene's look or beside a light word in its stage wish.
    if (firstAnswer(record) case final answer?) {
      final texts = answerTexts(answer);
      if (texts.looks.any(_lookSide.hasMatch) ||
          texts.wishes
              .any((w) => _sideWords.hasMatch(w) && _lightWords.hasMatch(w))) {
        t.add('stories stating a scene light\'s side the stage can\'t take');
      }
    }
    final path = record['script'];
    if (path is! String || !File(path).existsSync()) continue;
    final content =
        decodeStory(jsonDecode(File(path).readAsStringSync())).content;
    if (content is! ScriptedStory) continue;
    final script = content.script;
    var pitchBlack = false, pitchBlackLit = false;
    var rainbow = false, rainbowWithRainOrSun = false;
    final chosen = <String>[];
    for (final scene in script.scenes) {
      t.add('scenes');
      final time = scene.look.time.id;
      t.add('time/$time');
      chosen.add(time);
      used.add(_ofTen(time));
      if (const {'day', 'noon', 'night'}.contains(time)) {
        t.add('scenes at day, noon or night');
      }
      if (scene.look.lightOn != null) t.add('scenes with lightOn');
      var dark = time == 'pitchBlack', lit = false;
      var sceneRainbow = false;
      var rainOrSun =
          const {'rainy', 'stormy', 'sunny'}.contains(scene.look.weather.id);
      // The stage plays every size within its limits (plan figure-balancing): a size step past
      // them is counted as limited, and a played size is checked against the stage's height.
      void size(double scale, {bool step = true}) {
        if (step) t.add('size steps');
        final played =
            FigureHeightLimits.sizeFactor(scale, baseShare: _baseHeightShare);
        if (step && played != scale) t.add('size steps the stage limits');
        if (played * _baseHeightShare > FigureHeightLimits.max + 1e-9) {
          t.add('size steps past the stage');
        }
      }

      for (final p in scene.onStage) {
        size(p.scale, step: false);
      }
      void walk(List<TimelineStep> steps) {
        for (final step in steps) {
          switch (step) {
            case TogetherStep(:final steps):
              walk(steps);
            case EnterStep(:final scale) when scale != 1.0:
              size(scale);
            case ScaleStep(:final factor):
              size(factor);
            case LookStep(:final time, :final weather):
              if (time != null) {
                t.add('look steps changing the time');
                chosen.add('> ${time.id}');
                used.add(_ofTen(time.id));
                if (time.id == 'pitchBlack') dark = true;
              }
              if (weather != null &&
                  const {'rainy', 'stormy', 'sunny'}.contains(weather.id)) {
                rainOrSun = true;
              }
            case LightStep():
              t.add('light effects');
              t.add('light effects naming a source or from');
              t.add('light effects with a source');
              t.add('directed lights');
              lit = true;
            case GlowStep():
              lit = true;
            case StageEffectStep(
                :final effect,
                :final settings,
                :final variant
              ):
              if (effect.category == 'weather') {
                if (effect.id.startsWith('weather:rainbow')) {
                  sceneRainbow = true;
                }
                if (effect.id.startsWith('weather:rain') &&
                        !effect.id.startsWith('weather:rainbow') ||
                    effect.id.startsWith('weather:storm')) {
                  rainOrSun = true;
                }
              }
              if (variant != null && variant.id.startsWith('rainbow.')) {
                sceneRainbow = true;
              }
              if (effect.category == 'transition') {
                t.add('changes of light');
                chosen.add('> ${effect.id}');
              }
              if (effect.category != 'light') break;
              lit = true;
              t.add('light effects');
              t.add('light/${effect.segments.skip(1).join(':')}');
              final from = settings.word('from');
              if (step.source != null) t.add('light effects with a source');
              if (from != null) t.add('light effects with from');
              if (step.source != null || from != null) {
                t.add('light effects naming a source or from');
              }
              if (settings.word('tint') != null) {
                t.add('light effects with a tint');
              }
              for (final shape in ['side', 'patch']) {
                if (settings.word('shape') == shape) t.add('shape $shape');
              }
              for (final name in ['kelvin', 'radius']) {
                if (settings.number(name) != null) t.add('setting $name');
              }
              if (settings.word('beam') != null) t.add('setting beam');
              if (settings.word(EffectSettings.more) != null) {
                t.add('light effects with unread words');
              }
              if (effect.id.startsWith('light:sun')) rainOrSun = true;
              if (effect.id.startsWith('light:torch')) {
                t.add('torch uses');
                // A burning torch (Decision 6): one that flickers or burns orange or red
                // (a warm tint alone is what the request asks of every light).
                final tint = settings.word('tint');
                final flicker = settings.word('flicker');
                if (const {'orange', 'red'}.contains(tint) ||
                    (flicker != null && flicker != 'none')) {
                  t.add('torch uses meant as a burning torch');
                }
              }
            default:
          }
        }
      }

      walk([...?scene.travel?.during, ...scene.timeline]);
      if (dark) {
        pitchBlack = true;
        if (lit) pitchBlackLit = true;
      }
      if (sceneRainbow) {
        rainbow = true;
        if (rainOrSun) rainbowWithRainOrSun = true;
      }
    }
    choices.putIfAbsent(model, () => {})[record['prompt']! as String] =
        chosen.join(', ');
    if (pitchBlack) {
      t.add('stories with pitchBlack');
      if (wish != LightWish.totalDarkness) t.add('pitchBlack unasked');
      if (pitchBlackLit) t.add('pitchBlack with a light named');
    }
    if (rainbow) {
      t.add('stories with a rainbow');
      if (wish != LightWish.rainbow) t.add('rainbow unasked');
      if (rainbowWithRainOrSun) t.add('rainbow with rain or sun');
    }
  }
  return {
    for (final MapEntry(key: model, value: t) in tallies.entries)
      model: (
        counts: {
          ...Map.fromEntries(t.counts.entries.toList()
            ..sort((a, b) => a.key.compareTo(b.key))),
          'times of the ten used': times[model]!.intersection(_tenTimes).length,
          'rate/day, noon or night %':
              t.percent('scenes at day, noon or night', 'scenes'),
          'rate/source or from %': t.percent(
              'light effects naming a source or from', 'light effects'),
        },
        choices: Map.fromEntries((choices[model] ?? const {}).entries.toList()
          ..sort((a, b) => a.key.compareTo(b.key))),
        words: Map.fromEntries(words[model]!.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value))),
      ),
  };
}

/// One threshold of the plan's Acceptance on a model's counts.
typedef LightsThreshold = ({String name, bool met, String measured});

/// The thresholds (plan writer-lights, Acceptance), fixed before the first send: at least five
/// of the ten times across the stories; at most half of the scenes at day, noon or night; at
/// least 60 % of the light effects name a source or `from`; pitch black in no story that
/// doesn't ask for total darkness; valid stories no fewer than the last recorded rate (all of
/// them: the shadow rounds, the audiences' check) minus one story; no figure past the stage
/// after a size step.
List<LightsThreshold> lightsThresholds(Map<String, num> counts) {
  num n(String key) => counts[key] ?? 0;
  return [
    (
      name: 'at least five of the ten times',
      met: n('times of the ten used') >= 5,
      measured: '${n('times of the ten used')} of 10',
    ),
    (
      name: 'at most half of the scenes at day, noon or night',
      met: n('rate/day, noon or night %') <= 50,
      measured: '${n('scenes at day, noon or night')} of ${n('scenes')} '
          '(${n('rate/day, noon or night %')} %)',
    ),
    (
      name: 'at least 60 % of the light effects name a source or from',
      met: n('light effects') > 0 && n('rate/source or from %') >= 60,
      measured: '${n('light effects naming a source or from')} of '
          '${n('light effects')} (${n('rate/source or from %')} %)',
    ),
    (
      name: 'pitch black only where total darkness is asked',
      met: n('pitchBlack unasked') == 0,
      measured: '${n('pitchBlack unasked')} unasked, '
          '${n('stories with pitchBlack')} in all',
    ),
    (
      name: 'valid stories: all but one at most',
      met: n('valid') >= n('stories') - 1,
      measured: '${n('valid')} of ${n('stories')}',
    ),
    (
      name: 'no figure past the stage after a size step',
      met: n('size steps past the stage') == 0,
      measured: '${n('size steps past the stage')} past it as played; the '
          'stage limits ${n('size steps the stage limits')} of '
          '${n('size steps')} size steps',
    ),
  ];
}

/// A round's scores as JSON (the counts, choices, words and thresholds by model).
Map<String, Object?> lightsReport(Map<String, LightsScore> scores) => {
      for (final MapEntry(key: model, value: s) in scores.entries)
        model: {
          'counts': s.counts,
          'thresholds': [
            for (final t in lightsThresholds(s.counts))
              {'name': t.name, 'met': t.met, 'measured': t.measured},
          ],
          'choices': s.choices,
          'words': s.words,
        },
    };
