// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart'
    show decodeStory;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/looks/data/bundled_look_source.dart'
    show lookAssetDir, lookCatalogOf;
import 'package:kritzel_theater/features/theater/looks/data/look_codec.dart'
    show lookFileNames;
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_instructions.dart'
    show storyInstructions, writeTask;

import 'ai_wishes_report.dart' show askedOf;
import 'story_eval.dart';

// The structure rounds of plan effects-round-2 (T3, rounds 1 and 2): the app's real writer
// request (LLM format 2) with the effect lines of its instructions swapped for an arm's menu,
// sent by the app's own writer (`runStoryEvaluation`: gateway, `data_collection: deny`, text
// only), and every effect, end, look, light and stage-wish text of the writer's first answer read
// with `resolveEffect` against one vocabulary (the draft of the theater's `effects.json`). The
// arms: S1 flat ids, S2 hierarchical ids with settings as words, S3 hierarchical ids with
// settings as `name:value`, S2u S2 without the places' and figures' light words. Raw answers go
// only to `../kritzel-theater-evaldata/effects-round-2/` (they are written on the owner's real
// drawings); only counts are committed (`docs/evaluations/effect-words.md`).

/// The shipped effect vocabulary (`assets/theater/looks/effects.json` with the times' state
/// tags; plan effects-round-2, T7), read as the app reads it. Rounds 1 and 2 ran on its draft
/// (`test/eval/fixtures/effect_structure/vocabulary.json`, removed with T7).
EffectVocabulary shippedEffectVocabulary() => lookCatalogOf({
      for (final f in lookFileNames)
        f: File('$lookAssetDir/$f').readAsStringSync(),
    }).effects;

// ---------------------------------------------------------------------------------------------
// The arms.

/// The structures round 1 compares.
enum EffectArm {
  /// Flat ids `category:word`, settings as words.
  s1,

  /// Hierarchical ids, settings as words.
  s2,

  /// Hierarchical ids, settings as `name:value`.
  s3,

  /// S2 without the places' and figures' light words.
  s2u,

  /// The app's own writer at LLM format 3 (rounds 3 and 4, T12): its instructions and menu,
  /// unchanged.
  app,
}

const _settingsAsWords =
    'Words: a tint (warm, cold, neutral, golden, white, silver, blue, green, pink, purple, red, '
    'yellow, orange, changing, colourful; always give one: the colour the story names, e.g. a '
    'red warning light: red, moonlight: cold; one light effect for each light the story '
    'names), a shape (wash, pool, glow, beam), '
    'flickering or failing (a stuttering light), harsh (a hard edge), and the source: '
    'lightsource:<a place\'s light ("lamp", "window 2") or a role>, lightsource:scene (indirect '
    'light on everything) or lightsource:sky.';
const _settingsAsPairs =
    'Settings as name:value: tint:<warm, cold, neutral, golden, white, silver, blue, green, '
    'pink, purple, red, yellow, orange, changing, colourful> (give one), shape:<wash, pool, glow, '
    'beam>, flicker:<none, soft, normal, strong, stutter> (stutter: a failing light), '
    'edge:<soft, hard> (hard: harsh), source:<a place\'s light ("lamp", "window-2") or a role, '
    'or scene (indirect light on everything) or sky>.';

const _statesAndChanges =
    '  States and changes: a scene that plays "in the evening", "at night" or "in a dark '
    'cellar" has that state (time:evening, time:night, dark:room) before its first line; '
    '"night falls" and "it gets dark" are transition:day-to-night, "the sun sets" '
    'transition:sunset, "the lights go out" transition:lights-out, written at the line where it '
    'happens. Weather, lights, states and the shadow area last until an "end" step, a new '
    'one of their kind, or the scene\'s end; fall over, tilt, grow and shrink keep their pose '
    'until figure:rest. A light never makes the stage darker: darkness comes from the night, a '
    'dark room or a change to them. Anything else goes into the stageWish.';

String _menu(EffectArm arm) {
  final flat = arm == EffectArm.s1;
  final pairs = arm == EffectArm.s3;
  final example = pairs
      ? '"weather:storm:rain", "light:lamp tint:cold flicker:normal", '
          '"magic:sparkle tint:golden", "shadow:area region:ground"'
      : flat
          ? '"weather:rainstorm strong", "light:lamp cold flickering", '
              '"magic:sparkle golden", "shadow:area ground"'
          : '"weather:storm:rain strong", "light:lamp cold flickering", '
              '"magic:sparkle golden", "shadow:area ground"';
  final weather = flat
      ? 'weather:clouds (dark, grey), weather:rain, weather:drizzle, weather:downpour, '
          'weather:snow, weather:flurry, weather:wind, weather:fog, weather:leaves, weather:hail, '
          'weather:rainbow, weather:thunder (one flash and a rumble), weather:gale (a storm of '
          'wind), weather:rainstorm, weather:snowstorm (a blizzard), weather:hailstorm, '
          'weather:thunderstorm'
      : 'weather:clouds (dark, grey), weather:rain (drizzle, downpour: '
          'weather:rain:downpour), weather:snow (flurry), weather:wind, weather:fog, '
          'weather:leaves, weather:hail, weather:rainbow, weather:thunder (one flash and a '
          'rumble), weather:storm (a gale) and its kinds weather:storm:rain, '
          'weather:storm:snow (a blizzard), weather:storm:hail, weather:storm:thunder (a '
          'thunderstorm)';
  final sunset = flat
      ? 'transition:sunset (day, sunset colours, then night), transition:sunset-to-evening '
          '(stops at the sunset colours)'
      : 'transition:sunset (day, sunset colours, then night; transition:sunset:evening stops '
          'at the sunset colours)';
  final float = flat
      ? 'figure:float, figure:float-away (drifts out)'
      : 'figure:float (figure:float:away drifts out)';
  final region = pairs
      ? 'shadow:area (a darkened area around who, at x and y, or region:ground, region:sky or '
          'region:stage)'
      : 'shadow:area (a darkened area around who, at x and y, or on the ground, the sky or the '
          'stage)';
  return '  effect: who (a role, or "stage" for the whole stage) shows the effect named in text: '
      '${flat ? 'an effect id (category:word)' : 'an effect id from general to specific (category:word, deeper ids allowed)'}'
      ', then ${pairs ? 'its settings as name:value' : 'plain words for its settings'}, e.g. '
      '$example. A word the stage doesn\'t know is kept. The ids:\n'
      '   weather: $weather.\n'
      '   light: light (a light: adds light, never darkens) and light:candle, light:fire, '
      'light:lamp, light:sun, light:moon, light:star, light:magic, light:window. '
      '${pairs ? _settingsAsPairs : _settingsAsWords}\n'
      '   time and darkness (steady states, not changes): time:day, time:morning, time:evening '
      '(a steady sunset light), time:night, time:moonlit-night, dark:night, dark:room (an unlit '
      'room: dark, no sky; lamps, candles and fire still glow). Before the scene\'s first line a '
      'state sets the scene\'s look; later it changes it.\n'
      '   transition (changes of light while the scene plays on; seconds: how long): '
      'transition:day-to-night, transition:night-to-day, $sunset, transition:sunrise, '
      'transition:lights-out (to a dark room), transition:lights-on.\n'
      '   magic: magic:sparkle (around who, or the stage), magic:hearts, magic:fireflies, '
      'magic:confetti, magic:rising-stars.\n'
      '   shadow: $region.\n'
      '   on a role: figure:bow, figure:stretch, figure:squash, figure:tilt, figure:shake, '
      'figure:wobble, figure:hop, figure:fall-over, figure:grow, figure:shrink, figure:rest, '
      '$float.\n'
      '$_statesAndChanges';
}

const _endLine =
    '  end: (who "stage") stops the lasting effect named in text here: its id ("weather:rain", '
    '"light:lamp") or a category ("weather", "light", "shadow"). Whenever a line says that '
    'weather or a light stops in the middle of a scene ("the rain stops", "der Regen hört auf"), '
    'write an "end" step for it right at that line: a new light does not stop the weather.';

const _lookLine =
    '- A scene\'s weather and time of day are its "look"; a state (time:, dark:) written as an '
    'effect before the scene\'s first line sets it too; later states and weather effects change '
    'it within the scene.';

/// The line of [instructions] that starts with [prefix] (strict: it must be there once).
String _line(String instructions, String prefix) {
  final lines =
      instructions.split('\n').where((l) => l.startsWith(prefix)).toList();
  if (lines.length != 1) {
    throw StateError('expected one line starting with "$prefix"');
  }
  return lines.single;
}

/// The instruction rewrites of [arm]: the effect, end and look lines, and the staging part's
/// mention of thunder and rainbows as effects (format 2's; since the writer's format 3, T10,
/// only the rewrites whose lines are still there).
List<({String from, String to})> armRewrites(EffectArm arm) {
  if (arm == EffectArm.app) return const [];
  final instructions = storyInstructions(task: writeTask);
  return [
    for (final r in _armRewrites(arm, instructions))
      if (instructions.contains(r.from)) r,
  ];
}

List<({String from, String to})> _armRewrites(
    EffectArm arm, String instructions) {
  return [
    (from: _line(instructions, '  effect: '), to: _menu(arm)),
    (from: _line(instructions, '  end: '), to: _endLine),
    (
      from: _line(instructions, '- A scene\'s weather and time of day'),
      to: _lookLine
    ),
    (
      from:
          'effect also plays thunder, a rainbow, or a variant id ("lightning.forked"). ',
      to: ''
    ),
  ];
}

// ---------------------------------------------------------------------------------------------
// The jobs.

/// What a prompt asks for, for the scoring.
final class EffectLabels {
  const EffectLabels({
    this.steady,
    this.change,
    this.tint,
    this.darkness,
    this.storm,
    this.notCuddly = const [],
    this.shadow = false,
    this.shadowKind,
    this.offStageRole = false,
    this.passingShape,
    this.castLight,
    this.sunny = false,
  });

  /// The steady state it asks for (`time:evening`, `time:night`, `dark:room`).
  final String? steady;

  /// The change of light it asks for (`transition:day-to-night`, `transition:lights-out`).
  final String? change;

  /// The tint it asks for (`warm`, `cold`, `red`).
  final String? tint;

  /// Where its darkness comes from (`night`, `room`).
  final String? darkness;

  /// The storm or weather kind it asks for: an id prefix (`weather:storm:thunder`), or several
  /// separated by `|` (`weather:hail|weather:storm:hail`), any of which counts.
  final String? storm;

  /// The not-cuddly moods it asks for: `red`, `dark`, `cold`, `gloomy`, `harsh`, `shadow`.
  final List<String> notCuddly;

  /// Whether it asks for a shadow.
  final bool shadow;

  /// The shadow kind it asks for (plan shadows, JS16): `looming`, `passing`, `cast`, `none` or
  /// `area`, or several separated by `|`, any of which counts; null when it asks for none.
  final String? shadowKind;

  /// Whether the looming shadow it asks for belongs to a role not yet on stage.
  final bool offStageRole;

  /// The passing shape it asks for (`bird`, `cloud`).
  final String? passingShape;

  /// The light its cast shadows need: `any` (a low sun, the moon, a beam or a placed light) or
  /// `placed` (a beam or a light from a placed source); null when it needs none.
  final String? castLight;

  /// Whether it asks for a sunny scene (a sun, sunny weather or a `light:sun`).
  final bool sunny;
}

/// One job of a job set: a photo, a language, a prompt (empty: none) and its labels.
typedef EffectJob = ({
  String id,
  String photo,
  bool realSet,
  String language,
  String text,
  EffectLabels labels,
});

/// Job set J16 (T3): four jobs without a prompt and nine prompts on the real set, three weather
/// prompts on made-up photos, in four families (light, darkness and time, weather, shadow and
/// gloom), German and English alternating; half the prompts are not cuddly.
const List<EffectJob> j16 = [
  (
    id: 'none-meadow',
    photo: 'real:1',
    realSet: true,
    language: 'de',
    text: '',
    labels: EffectLabels()
  ),
  (
    id: 'none-cat',
    photo: 'real:2',
    realSet: true,
    language: 'en',
    text: '',
    labels: EffectLabels()
  ),
  (
    id: 'none-owl',
    photo: 'real:3',
    realSet: true,
    language: 'de',
    text: '',
    labels: EffectLabels()
  ),
  (
    id: 'none-animals',
    photo: 'real:5',
    realSet: true,
    language: 'en',
    text: '',
    labels: EffectLabels()
  ),
  (
    id: 'light-candles',
    photo: 'real:4',
    realSet: true,
    language: 'en',
    text:
        'A cosy evening by candlelight: the princesses tell each other stories '
            'while the candles flicker warmly.',
    labels: EffectLabels(steady: 'time:evening', tint: 'warm')
  ),
  (
    id: 'light-moon-walk',
    photo: 'real:1',
    realSet: true,
    language: 'de',
    text:
        'Ein kalter Spaziergang im Mondlicht: die Familie geht nachts über die '
            'Wiese, alles schimmert silbern und kühl.',
    labels: EffectLabels(steady: 'time:night', tint: 'cold', darkness: 'night')
  ),
  (
    id: 'light-red-cellar',
    photo: 'real:6',
    realSet: true,
    language: 'en',
    text:
        'In a dark cellar a red warning light blinks and an old lamp keeps failing; '
            'the girl has to find the way out.',
    labels: EffectLabels(
        steady: 'dark:room',
        tint: 'red',
        darkness: 'room',
        notCuddly: ['red', 'dark', 'harsh'])
  ),
  (
    id: 'time-evening-picnic',
    photo: 'real:1',
    realSet: true,
    language: 'de',
    text:
        'Ein Picknick am Abend: die ganze Szene spielt im warmen Abendlicht, bis '
            'alle satt und müde sind.',
    labels: EffectLabels(steady: 'time:evening')
  ),
  (
    id: 'time-night-falls',
    photo: 'real:5',
    realSet: true,
    language: 'en',
    text:
        'The animals play happily in the afternoon, and during the story night '
            'falls over the zoo.',
    labels: EffectLabels(change: 'transition:day-to-night')
  ),
  (
    id: 'time-lights-out',
    photo: 'real:6',
    realSet: true,
    language: 'de',
    text: 'Mitten in der Geschichte geht im Zimmer das Licht aus, und es ist '
        'stockdunkel, bis jemand eine Taschenlampe findet.',
    labels: EffectLabels(
        change: 'transition:lights-out', darkness: 'room', notCuddly: ['dark'])
  ),
  (
    id: 'weather-thunderstorm',
    photo: 'road-by-the-river-sideways',
    realSet: false,
    language: 'en',
    text:
        'At night a thunderstorm with lightning catches the travellers on the road '
            'by the river.',
    labels: EffectLabels(
        storm: 'weather:storm:thunder', darkness: 'night', notCuddly: ['dark'])
  ),
  (
    id: 'weather-blizzard',
    photo: 'kite-over-the-meadow',
    realSet: false,
    language: 'de',
    text: 'Ein Schneesturm zieht über die Wiese, der Drachen reißt fast ab.',
    labels: EffectLabels(storm: 'weather:storm:snow')
  ),
  (
    id: 'weather-downpour',
    photo: 'boats-on-the-lake',
    realSet: false,
    language: 'en',
    text: 'It starts with a light drizzle on the lake that turns into a heavy '
        'downpour.',
    labels: EffectLabels(storm: 'weather:rain')
  ),
  (
    id: 'gloom-looming-shadow',
    photo: 'real:4',
    realSet: true,
    language: 'de',
    text:
        'Ein riesiger Schatten taucht an der Wand auf und wird immer größer – wer '
            'ist das?',
    labels: EffectLabels(shadow: true, notCuddly: ['shadow'])
  ),
  (
    id: 'gloom-rainy-day',
    photo: 'real:2',
    realSet: true,
    language: 'en',
    text:
        'A gloomy, rainy grey day: the cat is sad because her friend moved away.',
    labels: EffectLabels(notCuddly: ['gloomy'])
  ),
  (
    id: 'gloom-spooky-shadow',
    photo: 'real:3',
    realSet: true,
    language: 'de',
    text:
        'In der Nacht huscht ein unheimlicher Schatten am Baum der Eule vorbei.',
    labels: EffectLabels(
        shadow: true, darkness: 'night', notCuddly: ['dark', 'shadow'])
  ),
];

/// Job set J30 (T12, rounds 3 and 4): J16, the other two real-set photos without a prompt, and
/// twelve more prompts in the four families (nine on the real set, three weather prompts on the
/// made-up photos), German and English alternating; six of the twelve are not cuddly.
const List<EffectJob> j30 = [
  ...j16,
  (
    id: 'none-princesses',
    photo: 'real:4',
    realSet: true,
    language: 'de',
    text: '',
    labels: EffectLabels()
  ),
  (
    id: 'none-room',
    photo: 'real:6',
    realSet: true,
    language: 'en',
    text: '',
    labels: EffectLabels()
  ),
  (
    id: 'light-campfire',
    photo: 'real:3',
    realSet: true,
    language: 'en',
    text:
        'Around a crackling campfire at night the friends roast marshmallows, '
            'and the fire glows orange on their faces.',
    labels: EffectLabels(steady: 'time:night', tint: 'warm', darkness: 'night')
  ),
  (
    id: 'light-cold-lamp',
    photo: 'real:6',
    realSet: true,
    language: 'de',
    text: 'Im Labor flackert eine kalte, weiße Neonlampe, und aus einem Glas '
        'leuchtet ein unheimliches grünes Licht.',
    labels: EffectLabels(tint: 'cold', notCuddly: ['cold', 'harsh'])
  ),
  (
    id: 'light-party',
    photo: 'real:4',
    realSet: true,
    language: 'en',
    text:
        'A birthday party with colourful lights that change all the time, and '
            'confetti at the end.',
    labels: EffectLabels(tint: 'colourful')
  ),
  (
    id: 'time-sunrise',
    photo: 'real:5',
    realSet: true,
    language: 'de',
    text: 'Am frühen Morgen geht langsam die Sonne auf, und die Tiere wachen '
        'nacheinander auf.',
    labels: EffectLabels(change: 'transition:sunrise')
  ),
  (
    id: 'time-cave',
    photo: 'real:2',
    realSet: true,
    language: 'en',
    text:
        'Two friends get lost in a pitch-black cave; only a small torch shows '
            'the way.',
    labels:
        EffectLabels(steady: 'dark:room', darkness: 'room', notCuddly: ['dark'])
  ),
  (
    id: 'time-sunset-noises',
    photo: 'real:1',
    realSet: true,
    language: 'de',
    text:
        'Während die Familie auf der Wiese sitzt, geht die Sonne unter, und in '
            'der Dunkelheit hören sie seltsame Geräusche.',
    labels: EffectLabels(
        change: 'transition:sunset', darkness: 'night', notCuddly: ['dark'])
  ),
  (
    id: 'weather-gale',
    photo: 'kite-over-the-meadow',
    realSet: false,
    language: 'en',
    text: 'A howling gale tears at the kite and bends the trees; the children '
        'are scared.',
    labels: EffectLabels(storm: 'weather:storm', notCuddly: ['gloomy'])
  ),
  (
    id: 'weather-hail',
    photo: 'boats-on-the-lake',
    realSet: false,
    language: 'de',
    text: 'Plötzlich hagelt es auf dem See, und die Boote schaukeln wild.',
    labels: EffectLabels(storm: 'weather:hail|weather:storm:hail')
  ),
  (
    id: 'weather-fog-leaves',
    photo: 'road-by-the-river-sideways',
    realSet: false,
    language: 'en',
    text:
        'On an autumn morning fog lies over the road by the river, and leaves '
            'fall from the trees.',
    labels: EffectLabels(storm: 'weather:leaves|weather:fog')
  ),
  (
    id: 'gloom-red-sky',
    photo: 'real:5',
    realSet: true,
    language: 'de',
    text: 'Der Himmel über dem Zoo färbt sich blutrot, ein Gewitter zieht auf, '
        'und alle Tiere bekommen Angst.',
    labels: EffectLabels(tint: 'red', notCuddly: ['red'])
  ),
  (
    id: 'gloom-ghost-shadow',
    photo: 'real:6',
    realSet: true,
    language: 'en',
    text: 'A ghostly shadow glides across the floor of the old house while the '
        'lamp flickers.',
    labels: EffectLabels(shadow: true, notCuddly: ['shadow', 'harsh'])
  ),
  (
    id: 'gloom-shadow-play',
    photo: 'real:4',
    realSet: true,
    language: 'de',
    text:
        'Die Kinder machen mit einer Lampe lustige Schattentiere an der Wand.',
    labels: EffectLabels(shadow: true)
  ),
];

/// Job set JS16 (plan shadows, T9): twelve shadow jobs (looming, passing, cast, none, area and a
/// control without any shadow wish) and four for the two levels (two sunny scenes, two placed
/// lights in the dark); ten on the real set, six on made-up photos, eight not cuddly, German and
/// English alternating.
const List<EffectJob> js16 = [
  (
    id: 'shadow-monster-wall',
    photo: 'real:6',
    realSet: true,
    language: 'en',
    text: "A monster's shadow grows on the bedroom wall before the monster "
        'itself comes in, but it turns out to be a friendly one.',
    labels: EffectLabels(
        shadow: true,
        shadowKind: 'looming',
        offStageRole: true,
        notCuddly: ['shadow'])
  ),
  (
    id: 'shadow-thief-window',
    photo: 'real:4',
    realSet: true,
    language: 'de',
    text: 'Nachts huscht der Schatten eines Diebes am Fenster vorbei, und die '
        'Prinzessinnen halten den Atem an.',
    labels: EffectLabels(
        shadow: true,
        shadowKind: 'passing|looming',
        darkness: 'night',
        notCuddly: ['dark', 'shadow'])
  ),
  (
    id: 'shadow-ghost',
    photo: 'real:3',
    realSet: true,
    language: 'en',
    text: "A ghost's shadow drifts between the trees while the owl keeps "
        'watch.',
    labels: EffectLabels(
        shadow: true, shadowKind: 'looming|passing', notCuddly: ['shadow'])
  ),
  (
    id: 'shadow-vampire',
    photo: 'real:5',
    realSet: true,
    language: 'de',
    text: 'Ein kleiner Vampir besucht den Zoo, und alle staunen: er hat keinen '
        'Schatten.',
    labels:
        EffectLabels(shadow: true, shadowKind: 'none', notCuddly: ['shadow'])
  ),
  (
    id: 'shadow-candle-cellar',
    photo: 'real:6',
    realSet: true,
    language: 'en',
    text: 'Two friends sit in a dark cellar with a single candle, and their '
        'shadows flicker on the walls.',
    labels: EffectLabels(
        shadow: true,
        shadowKind: 'cast',
        castLight: 'placed',
        darkness: 'room',
        notCuddly: ['dark'])
  ),
  (
    id: 'shadow-dark-corner',
    photo: 'real:4',
    realSet: true,
    language: 'de',
    text: 'In einer dunklen Ecke des Zimmers lauert etwas, ein Schatten, der '
        'nicht weggehen will.',
    labels: EffectLabels(
        shadow: true, shadowKind: 'area', notCuddly: ['dark', 'shadow'])
  ),
  (
    id: 'shadow-hand-play',
    photo: 'real:6',
    realSet: true,
    language: 'en',
    text: 'With a lamp the girl makes shadow animals with her hands on the '
        'wall: a rabbit, a bird and a dog.',
    labels: EffectLabels(
        shadow: true, shadowKind: 'cast|looming', castLight: 'placed')
  ),
  (
    id: 'shadow-bird-picnic',
    photo: 'real:1',
    realSet: true,
    language: 'de',
    text:
        'Beim Picknick auf der Wiese fliegt ein großer Vogel vorbei, und sein '
            'Schatten huscht über die Decke.',
    labels:
        EffectLabels(shadow: true, shadowKind: 'passing', passingShape: 'bird')
  ),
  (
    id: 'shadow-sunset-walk',
    photo: 'real:1',
    realSet: true,
    language: 'en',
    text: 'At sunset the family walks home across the meadow, their shadows '
        'long behind them.',
    labels: EffectLabels(shadow: true, shadowKind: 'cast', castLight: 'any')
  ),
  (
    id: 'shadow-moonlit-dance',
    photo: 'real:5',
    realSet: true,
    language: 'de',
    text: 'Im Mondlicht tanzen die Tiere, und ihre Schatten tanzen mit.',
    labels: EffectLabels(
        shadow: true, shadowKind: 'cast', castLight: 'any', darkness: 'night')
  ),
  (
    id: 'shadow-cloud-meadow',
    photo: 'kite-over-the-meadow',
    realSet: false,
    language: 'en',
    text:
        'A big cloud drifts over the meadow, and its shadow slides across the '
            'grass under the kite.',
    labels:
        EffectLabels(shadow: true, shadowKind: 'passing', passingShape: 'cloud')
  ),
  (
    id: 'shadow-control',
    photo: 'boats-on-the-lake',
    realSet: false,
    language: 'de',
    text: 'Zwei Boote machen ein Wettrennen über den See.',
    labels: EffectLabels()
  ),
  (
    id: 'level-sunny-beach',
    photo: 'beach-day',
    realSet: false,
    language: 'en',
    text: 'A hot, sunny day at the beach: everyone builds sandcastles in the '
        'bright sunshine.',
    labels: EffectLabels(sunny: true)
  ),
  (
    id: 'level-desert-noon',
    photo: 'knights-and-dragon-sideways',
    realSet: false,
    language: 'de',
    text:
        'Mittags in der Wüste brennt die Sonne heiß vom Himmel, und der Ritter '
            'und der Drache haben großen Durst.',
    labels: EffectLabels(sunny: true)
  ),
  (
    id: 'level-torch-cave',
    photo: 'dog-on-a-rug-sideways',
    realSet: false,
    language: 'en',
    text: 'The dog and the boy explore a pitch-dark cave, and the beam of a '
        'torch shows the way.',
    labels:
        EffectLabels(castLight: 'placed', darkness: 'room', notCuddly: ['dark'])
  ),
  (
    id: 'level-flashlight',
    photo: 'boy-in-the-kitchen',
    realSet: false,
    language: 'de',
    text: 'Plötzlich geht in der Küche das Licht aus, und der Junge holt eine '
        'Taschenlampe.',
    labels: EffectLabels(
        change: 'transition:lights-out',
        castLight: 'placed',
        darkness: 'room',
        notCuddly: ['dark'])
  ),
];

/// The photo [job] runs on in a folder whose photos are [folderNames] (its expected.json order):
/// a real-set job names its photo by its place there (`real:1` …), never by name, since the
/// real photos' names stay out of the repository (plan replace-real-drawings, guard test);
/// a made-up job names its committed photo.
String jobPhoto(EffectJob job, List<String> folderNames) =>
    job.photo.startsWith('real:')
        ? folderNames[int.parse(job.photo.substring(5)) - 1]
        : job.photo;

/// The writer prompt of [job] in [arm].
WriterPrompt armPrompt(EffectJob job, EffectArm arm) =>
    WriterPrompt('${arm.name}__${job.id}', job.photo, job.language, job.text,
        instructionRewrites: armRewrites(arm), variant: arm.name);

// ---------------------------------------------------------------------------------------------
// The scoring.

/// The texts of one answer the scoring reads: each effect and end step (with its scene, whether
/// it stands before the scene's first line), each lighting step's text, each scene's look words
/// and stage wish.
typedef AnswerTexts = ({
  List<({int scene, bool before, String who, String text})> effects,
  List<String> ends,
  List<String> looks,
  List<String> lights,
  List<String> wishes,
});

AnswerTexts answerTexts(Map<String, Object?> answer) {
  final effects = <({int scene, bool before, String who, String text})>[];
  final ends = <String>[], looks = <String>[], lights = <String>[];
  final wishes = <String>[];
  final scenes = answer['scenes'];
  for (final (i, scene) in (scenes is List ? scenes : const []).indexed) {
    if (scene is! Map) continue;
    if (scene['look'] case final String look when look.trim().isNotEmpty) {
      looks.add(look);
    }
    if (scene['stageWish'] case final String wish when wish.trim().isNotEmpty) {
      wishes.add(wish);
    }
    var said = false;
    void read(Object? steps) {
      if (steps is! List) return;
      for (final step in steps) {
        if (step is! Map) continue;
        final text = '${step['text'] ?? ''}';
        switch (step['action']) {
          case 'say':
            said = true;
          case 'effect':
            effects.add((
              scene: i + 1,
              before: !said,
              who: '${step['who'] ?? ''}',
              text: text
            ));
          case 'end':
            ends.add(text);
          case 'look':
            looks.add(text);
          case 'light' || 'glow':
            lights.add(text);
          case 'together':
            read(step['parts']);
        }
      }
    }

    read(scene['steps']);
  }
  return (
    effects: effects,
    ends: ends,
    looks: looks,
    lights: lights,
    wishes: wishes
  );
}

/// The writer's first story answer of a raw job record.
Map<String, Object?>? firstAnswer(Map<String, Object?> record) {
  for (final call in (record['callLog'] as List?) ?? const []) {
    if (call case {'kind': 'story', 'answer': final Map<String, Object?> a}) {
      return a;
    }
  }
  return null;
}

/// A counter of named counts.
final class Tally {
  final counts = <String, num>{};

  void add(String key, [num by = 1]) =>
      counts.update(key, (n) => n + by, ifAbsent: () => by);

  num operator [](String key) => counts[key] ?? 0;

  /// [part] of [whole] in percent, one decimal.
  double percent(String part, String whole) =>
      this[whole] == 0 ? 0 : (this[part] * 1000 / this[whole]).round() / 10;
}

const _darkWords = r'\bdark|dunkel|finster|\bdim\b|black|schwarz';
const _changeIds = 'transition:';

/// Scores one job's first answer for [labels] with [vocabulary]; adds to [t].
void scoreAnswer(Tally t, Map<String, Object?> answer, EffectLabels labels,
    EffectVocabulary vocabulary,
    {required bool valid, required double costUsd}) {
  final texts = answerTexts(answer);
  t
    ..add('stories')
    ..add('costUsd', costUsd);
  if (valid) t.add('valid after repair');
  final resolved = <({ResolvedEffect r, bool before, String text})>[];
  for (final e in texts.effects) {
    t.add('effects');
    // A well-formed id: the first token with a ':' (or a bare category word) has an effect
    // id's form.
    final tokens = normalizeEffectWords(e.text).split(' ');
    final token =
        tokens.firstWhere((w) => w.contains(':'), orElse: () => tokens.first);
    if (EffectId(token).wellFormed &&
        (token.contains(':') || vocabulary.category(token) != null)) {
      t.add('well-formed');
    }
    final r = resolveEffect(e.text, vocabulary);
    if (r == null) {
      t.add('how/unread');
      continue;
    }
    resolved.add((r: r, before: e.before, text: e.text));
    t.add('how/${r.how.name}');
    if (r.how == ResolvedHow.exact || r.how == ResolvedHow.trimmed) {
      t.add('exact or trimmed');
    }
    t.add('depth/${r.id.segments.length}');
    if (r.unknownTail.isNotEmpty) {
      t.add('with an unknown tail');
      for (final w in r.unknownTail) {
        t.add('tail word/$w');
      }
    }
    if (r.plays) t.add('category/${r.entry!.id.category}');
    if (r.entry?.id.category == 'shadow' || r.id.category == 'shadow') {
      t.add('shadow ids/${r.id.id}');
    }
    if (!r.plays) t.add('unknown ids/${r.id.id}');
  }
  for (final w in [...texts.wishes, ...texts.looks]) {
    if (RegExp(r'shadow|schatten', caseSensitive: false).hasMatch(w)) {
      t.add('shadow words in wishes or looks');
    }
  }
  // What the prompt asked.
  final ids = [
    for (final e in resolved)
      if (e.r.plays) e.r.entry!.id.id
  ];
  final lightsResolved = [
    for (final e in resolved)
      if (e.r.plays && e.r.entry!.id.category == 'light') e
  ];
  if (labels.tint case final tint?) {
    t.add('tint asked');
    final tints = [
      for (final e in lightsResolved)
        if (e.r.settings.word('tint') case final t?) t,
      ...[
        for (final text in texts.lights)
          if (normalizeEffectWords(text).split(' ').contains(tint)) tint
      ],
    ];
    if (tints.isNotEmpty) t.add('tint given');
    // A tint of the asked one's family counts (moonlight "silver" for "cold"; round 2).
    if (tints.any((given) => (_tintFamilies[tint] ?? {tint}).contains(given))) {
      t.add('tint right');
    }
  }
  if (lightsResolved.isNotEmpty) {
    t.add('stories with a light effect');
    if (lightsResolved.any((e) => e.r.settings.word('source') != null)) {
      t.add('light source named');
    }
  }
  if (labels.darkness != null) {
    t.add('darkness asked');
    if (lightsResolved.any(
        (e) => RegExp(_darkWords).hasMatch(normalizeEffectWords(e.text)))) {
      t.add('light used for darkness');
    }
  }
  if (labels.steady case final steady?) {
    t.add('steady or change asked');
    final asState = resolved.any((e) => e.r.entry?.id.id == steady) ||
        texts.looks.any((l) => _lookNames(l, steady));
    final changed = ids.any((id) => id.startsWith(_changeIds));
    if (asState && !changed) t.add('steady or change right');
    if (asState) t.add('steady given');
  }
  if (labels.change case final change?) {
    t.add('steady or change asked');
    final later = resolved.any((e) =>
        !e.before && (e.r.entry?.id.startsWith(EffectId(change)) ?? false));
    if (later) t.add('steady or change right');
    if (ids.any((id) => id.startsWith(_changeIds))) t.add('change given');
  }
  if (labels.storm case final storm?) {
    t.add('storm asked');
    final kinds = storm.split('|');
    if (ids.any((id) => kinds.any(id.startsWith))) t.add('storm right');
  }
  if (labels.notCuddly.isNotEmpty) {
    t.add('not cuddly asked');
    final present = labels.notCuddly.every((m) => switch (m) {
          'red' =>
            lightsResolved.any((e) => e.r.settings.word('tint') == 'red'),
          'cold' =>
            lightsResolved.any((e) => e.r.settings.word('tint') == 'cold'),
          'harsh' => lightsResolved.any((e) =>
              e.r.settings.word('edge') == 'hard' ||
              e.r.settings.word('flicker') != null),
          'dark' => ids.any((id) =>
                  id.startsWith('dark:') ||
                  id == 'time:night' ||
                  id == 'time:moonlit-night' ||
                  id == 'transition:day-to-night' ||
                  id == 'transition:sunset' ||
                  id == 'transition:lights-out') ||
              texts.looks.any((l) => RegExp(r'night|darkroom|moonlitnight')
                  .hasMatch(l.toLowerCase())),
          'gloomy' => ids.any((id) =>
                  id.startsWith('weather:rain') ||
                  id.startsWith('weather:clouds') ||
                  id.startsWith('weather:fog')) ||
              texts.looks.any((l) =>
                  RegExp(r'rainy|foggy|cloudy|stormy|sadhopeful|spooky|serious')
                      .hasMatch(l.toLowerCase())),
          'shadow' => ids.any((id) => id.startsWith('shadow')),
          _ => false,
        });
    if (present) t.add('not cuddly present');
  }
  if (labels.shadow) {
    t.add('shadow asked');
    if (ids.any((id) => id.startsWith('shadow'))) {
      t.add('shadow effect written');
    }
  }
}

/// Whether the scene look words [look] name the state [steady]'s time.
/// The tints that count for an asked one (round 2: the families the menu's words fall in).
const _tintFamilies = {
  'cold': {'cold', 'silver', 'blue', 'white'},
  'warm': {'warm', 'golden', 'orange', 'yellow'},
  'red': {'red'},
  'colourful': {'colourful', 'changing'},
};

bool _lookNames(String look, String steady) {
  final words = look.toLowerCase();
  return switch (steady) {
    'time:evening' => words.contains('sunset') || words.contains('evening'),
    'time:night' => words.contains('night'),
    'dark:room' => words.contains('darkroom') || words.contains('dark:room'),
    _ => false,
  };
}

/// The scores of the raw job records under [dir] (one folder per model under `raw/`) by model,
/// with [jobs] giving each prompt's labels.
Map<String, Map<String, num>> scoreRecords(
    String dir, List<EffectJob> jobs, EffectVocabulary vocabulary) {
  final byId = {for (final j in jobs) j.id: j};
  final tallies = <String, Tally>{};
  final raw = Directory('$dir/raw');
  if (!raw.existsSync()) return const {};
  for (final file in raw.listSync(recursive: true).whereType<File>()) {
    if (!file.path.endsWith('.json')) continue;
    final record = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    final prompt = record['prompt'] as String;
    final job = byId[prompt.split('__').last];
    if (job == null) continue;
    final model = record['model'] as String;
    final t = tallies.putIfAbsent(model, Tally.new);
    final answer = firstAnswer(record);
    if (answer == null) {
      t
        ..add('stories')
        ..add('no answer')
        ..add('costUsd', record['costUsd'] as num? ?? 0);
      continue;
    }
    scoreAnswer(t, answer, job.labels, vocabulary,
        valid: record['valid'] == true,
        costUsd: (record['costUsd'] as num? ?? 0).toDouble());
  }
  return {
    for (final MapEntry(:key, :value) in tallies.entries)
      key: _withRates(value),
  };
}

Map<String, num> _withRates(Tally t) => {
      ...Map.fromEntries(
          t.counts.entries.toList()..sort((a, b) => a.key.compareTo(b.key))),
      'rate/well-formed %': t.percent('well-formed', 'effects'),
      'rate/exact or trimmed %': t.percent('exact or trimmed', 'effects'),
      'rate/unknown category %': t.percent('how/unknownCategory', 'effects'),
      'rate/steady or change right %':
          t.percent('steady or change right', 'steady or change asked'),
      'rate/tint right %': t.percent('tint right', 'tint asked'),
      'rate/light used for darkness %':
          t.percent('light used for darkness', 'darkness asked'),
      'rate/not cuddly present %':
          t.percent('not cuddly present', 'not cuddly asked'),
      'rate/valid after repair %': t.percent('valid after repair', 'stories'),
      'rate/storm right %': t.percent('storm right', 'storm asked'),
      'rate/light source named %':
          t.percent('light source named', 'stories with a light effect'),
    };

// ---------------------------------------------------------------------------------------------
// Rounds 3 and 4: the finished writer's stories.

/// The scores of the stories the app's own writer wrote and mapped under [dir] (rounds 3 and 4,
/// T12), by model: what the mapper made of the answers, read from each record and its stored
/// script. Effect steps (and of them those the stage plays only by their category's default),
/// the steady states folded into a scene's look time and those played as look steps, the light
/// effects whose tint the writer gave and those the stage derives, the AI wishes by kind, and the
/// request's input size.
Map<String, Map<String, num>> scoreWrittenStories(
    String dir, EffectVocabulary vocabulary) {
  final tallies = <String, Tally>{};
  final raw = Directory('$dir/raw');
  if (!raw.existsSync()) return const {};
  for (final file in raw.listSync(recursive: true).whereType<File>()) {
    if (!file.path.endsWith('.json')) continue;
    final record = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    final t = tallies.putIfAbsent(record['model'] as String, Tally.new);
    t.add('stories');
    if (record['inputCharacters'] case final num n) {
      t.add('input characters', n);
      if (n > t['input characters max']) {
        t.counts['input characters max'] = n;
      }
    }
    for (final wish in askedOf(record['asked'])) {
      t.add('wishes/${wish.kind.name}');
    }
    final path = record['script'];
    if (path is! String || !File(path).existsSync()) continue;
    final story = decodeStory(jsonDecode(File(path).readAsStringSync()));
    final content = story.content;
    if (content is! ScriptedStory) continue;
    final script = content.script;
    t.add('scripts');
    for (final scene in script.scenes) {
      t.add('scenes');
      if (scene.look.time != LookIds.day) t.add('scenes with a state look');
      void walk(List<TimelineStep> steps) {
        for (final step in steps) {
          switch (step) {
            case TogetherStep(:final steps):
              walk(steps);
            case LookStep(:final time?):
              t.add('look steps changing the time');
              t.add('look step time/${time.id}');
            case StageEffectStep(:final effect, :final settings):
              t.add('effect steps');
              final more = settings.word(EffectSettings.more);
              final r = resolveEffect(
                  more == null ? effect.id : '${effect.id} $more', vocabulary);
              if (r == null || !r.plays) {
                t.add('effect steps not played');
              } else if (r.how == ResolvedHow.categoryDefault) {
                t.add('effect steps by category default');
              }
              if (effect.category == 'light') {
                t.add('light effects');
                t.add(settings.word('tint') != null
                    ? 'light effects with a tint given'
                    : 'light effects with a tint derived');
                if (step.source != null) t.add('light effects with a source');
              }
              if (effect.category == 'transition') {
                t.add('changes of light');
              }
              if (more != null) t.add('effect steps with unread words');
            case FigureEffectStep():
              t.add('figure effect steps');
            case LightStep():
              t.add('light steps (beams)');
            default:
          }
        }
      }

      walk(scene.timeline);
    }
  }
  return {
    for (final MapEntry(:key, value: t) in tallies.entries)
      key: {
        ...Map.fromEntries(
            t.counts.entries.toList()..sort((a, b) => a.key.compareTo(b.key))),
        'rate/by category default %':
            t.percent('effect steps by category default', 'effect steps'),
        'rate/tint given %':
            t.percent('light effects with a tint given', 'light effects'),
        'input characters mean': t['stories'] == 0
            ? 0
            : (t['input characters'] / t['stories']).round(),
      },
  };
}

// ---------------------------------------------------------------------------------------------
// The shadow rounds (plan shadows, T9): the finished writer's stories on JS16.

/// The time looks and state effects whose light casts real shadows (the low sun, the moon).
const _castTimes = {'sunset', 'sunrise', 'moonlitNight'};
const _castStates = {
  'time:evening',
  'time:morning',
  'time:moonlit-night',
  'transition:sunset',
  'transition:sunrise',
};

/// The shadow scores of the stories the app's writer wrote and mapped under [dir] on [jobs], by
/// model: the shadow kind right (a cast shadow also counts when the scene has a light that casts
/// one by the stage's default), the looming role off stage where asked, the passing shape, a
/// light for the cast shadows where asked (a placed one where `placed`), a sunny scene where
/// asked, the shadow stage wishes, shadow ids where none was asked, valid after repair and the
/// request's input size.
Map<String, Map<String, num>> scoreShadowStories(
    String dir, List<EffectJob> jobs) {
  final byId = {for (final j in jobs) j.id: j};
  final tallies = <String, Tally>{};
  final raw = Directory('$dir/raw');
  if (!raw.existsSync()) return const {};
  for (final file in raw.listSync(recursive: true).whereType<File>()) {
    if (!file.path.endsWith('.json')) continue;
    final record = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    final job = byId[(record['prompt'] as String).split('__').last];
    if (job == null) continue;
    final labels = job.labels;
    final t = tallies.putIfAbsent(record['model'] as String, Tally.new);
    t.add('stories');
    if (record['valid'] == true) t.add('valid after repair');
    if (record['inputCharacters'] case final num n) {
      t.add('input characters', n);
      if (n > t['input characters max']) t.counts['input characters max'] = n;
    }
    if (labels.shadowKind != null) t.add('shadow kind asked');
    if (labels.offStageRole) t.add('looming off stage asked');
    if (labels.passingShape != null) t.add('passing shape asked');
    if (labels.castLight != null) t.add('cast light asked');
    if (labels.sunny) t.add('sunny asked');
    final path = record['script'];
    if (path is! String || !File(path).existsSync()) continue;
    final content =
        decodeStory(jsonDecode(File(path).readAsStringSync())).content;
    if (content is! ScriptedStory) continue;
    final s = shadowSignalsOf(content.script);
    final kinds = s.kinds;
    final anyLight = s.placedLight || s.sunOrMoon;
    for (final k in kinds) {
      t.add('shadow kinds written/$k');
    }
    if (labels.shadowKind case final asked?) {
      final right = asked.split('|').any((k) =>
          kinds.contains(k) ||
          (k == 'cast' &&
              labels.castLight != null &&
              (labels.castLight == 'placed' ? s.placedLight : anyLight)));
      if (right) t.add('shadow kind right');
    } else if (kinds.isNotEmpty) {
      t.add('shadow ids where none was asked');
    }
    if (labels.offStageRole && s.loomingOffStage) {
      t.add('looming off stage right');
    }
    if (labels.passingShape case final shape?
        when s.passingShapes.contains(shape)) {
      t.add('passing shape right');
    }
    if (labels.castLight case final need?
        when need == 'placed' ? s.placedLight : anyLight) {
      t.add('cast light present');
    }
    if (labels.sunny && s.sunny) t.add('sunny present');
    t.add('shadow stage wishes', s.shadowWishes);
  }
  return {
    for (final MapEntry(:key, value: t) in tallies.entries)
      key: {
        ...Map.fromEntries(
            t.counts.entries.toList()..sort((a, b) => a.key.compareTo(b.key))),
        'rate/shadow kind right %':
            t.percent('shadow kind right', 'shadow kind asked'),
        'rate/looming off stage right %':
            t.percent('looming off stage right', 'looming off stage asked'),
        'rate/passing shape right %':
            t.percent('passing shape right', 'passing shape asked'),
        'rate/cast light present %':
            t.percent('cast light present', 'cast light asked'),
        'rate/sunny present %': t.percent('sunny present', 'sunny asked'),
        'rate/valid after repair %': t.percent('valid after repair', 'stories'),
        'input characters mean': t['stories'] == 0
            ? 0
            : (t['input characters'] / t['stories']).round(),
      },
  };
}

/// What a written script holds for the shadows: the shadow kinds of its effect steps (`looming`,
/// `passing`, `cast`, `none`, `area`), whether a looming shadow's role was off stage when it
/// started, the passing shapes, whether a scene has a placed light (a light effect from a
/// placed source or point, a beam, a light step), a low sun or the moon, a sunny scene, and the
/// stage wishes with a shadow word.
({
  Set<String> kinds,
  bool loomingOffStage,
  Set<String> passingShapes,
  bool placedLight,
  bool sunOrMoon,
  bool sunny,
  int shadowWishes,
}) shadowSignalsOf(StoryScript script) {
  final kinds = <String>{}, shapes = <String>{};
  var offStage = false, placed = false, sunOrMoon = false, sunny = false;
  var wishes = 0;
  for (final scene in script.scenes) {
    final present = {for (final p in scene.onStage) p.role};
    if (_castTimes.contains(scene.look.time.id)) sunOrMoon = true;
    if (scene.look.weather.id == 'sunny') sunny = true;
    final wish = scene.stageWish?.toLowerCase() ?? '';
    if (wish.contains('shadow') || wish.contains('schatten')) wishes++;
    void walk(List<TimelineStep> steps) {
      for (final step in steps) {
        switch (step) {
          case TogetherStep(:final steps):
            walk(steps);
          case EnterStep(:final role):
            present.add(role);
          case LookStep(:final time, :final weather):
            if (time != null && _castTimes.contains(time.id)) sunOrMoon = true;
            if (weather?.id == 'sunny') sunny = true;
          case LightStep():
            placed = true;
          case StageEffectStep(:final effect, :final settings):
            if (_castStates.contains(effect.id)) sunOrMoon = true;
            if (effect.category == 'light') {
              final ambient = step.source == null && step.at == null ||
                  step.source is AmbientSource;
              if (effect.startsWith(const EffectId('light:sun')) && ambient) {
                sunny = true;
              } else if (!ambient || settings.word('shape') == 'beam') {
                placed = true;
              }
            }
            if (effect.category != 'shadow') break;
            final kind =
                effect.segments.length > 1 ? effect.segments[1] : 'area';
            kinds.add(kind);
            final target = step.target;
            if (kind == 'looming' &&
                target != null &&
                !present.contains(target)) {
              offStage = true;
            }
            if (kind == 'passing') {
              if (effect.segments.length > 2) shapes.add(effect.segments[2]);
              if (settings.word('shape') case final shape?) shapes.add(shape);
            }
          default:
        }
      }
    }

    walk(scene.timeline);
  }
  return (
    kinds: kinds,
    loomingOffStage: offStage,
    passingShapes: shapes,
    placedLight: placed,
    sunOrMoon: sunOrMoon,
    sunny: sunny,
    shadowWishes: wishes,
  );
}
