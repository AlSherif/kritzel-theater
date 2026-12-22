// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/ai_access/ai_access.dart';

import '../../../script/script.dart';
import 'staging_format.dart';

// The writer's LLM format (plan script-author, Decision 2): the answer's schema in the portable
// subset, the limits asked for and stored, and the words of its effects. Grown from the story
// spike's prototype (`test/eval/story_format.dart`, review B8): together groups instead of
// `withPrevious`, an `end` step for lasting effects (Decision 15), the look per story (Decision
// 13), entrances up and down at a size (format v3), places and figures by the request's opaque
// ids, scene ids for the change round. Version 2 (plan writer-looks) stages format v5: the
// staging fields and the lighting steps come from `staging_format.dart`.

/// The version of this format (what the model is asked and answers); stored nowhere, raised
/// when the schema or the meaning of a field changes (the eval's records name it).
const storyLlmFormatVersion = 2;

/// The longest text stored per answer field, in code points: far above what the instructions
/// ask for ([askedLimits]); an answer over them is refused, never cut (owner, 2026-12-15). The
/// script's own limits (`ScriptLimits`) are the same or higher.
const storyFieldLimits = <String, int>{
  'title': ScriptLimits.maxNameLength,
  'name': ScriptLimits.maxNameLength,
  'summary': 2000,
  'text': ScriptLimits.maxLineLength,
  'stageWish': ScriptLimits.maxStageWishLength,
};

/// What the instructions ask for per field, in characters (Decision 2).
const askedLimits = <String, int>{
  'title': 40,
  'name': 30,
  'summary': 200,
  'narration': 160,
  'dialogue': 120,
  'stageWish': 160,
};

/// The answer's token cap: room for a whole story with the model's reasoning.
const storyMaxOutputTokens = 16000;

/// The schema's name for the provider.
const storySchemaName = 'story';

/// The step actions.
const stepActions = [
  'say',
  'enter',
  'exit',
  'move',
  'wait',
  'bounce',
  'wiggle',
  'spin',
  'turn',
  'grow',
  'transform',
  'effect',
  'end',
  ...lightingActions,
];

/// The action of a together group (only in a scene's steps, not inside a group).
const togetherAction = 'together';

const stepSides = ['left', 'right', 'top', 'bottom', 'none'];

/// The scene transitions an older answer (format 1) names: no curtain (owner, 2026-12-19:
/// "Curtains: gone everywhere"); format 2 answers a transition object (`transitionSchema`).
const sceneTransitions = ['fade', 'cut', 'pan'];

/// The writer's `fade` as a scene change (format v5): a fade through paper at the normal pace,
/// as the v4 → v5 migration turns a stored fade (plan script-format-v5, Decision 7).
const writtenFade = Change(colour: ChangeColour.paper);

/// The writer's `curtain` (an older answer) as a scene change: a fade through the night colour,
/// as the migration turns a stored curtain.
const writtenCurtain = Change();
const roleVoices = ['deep', 'normal', 'high'];
const roleLooks = ['left', 'right'];

/// The story's mood (`StoryMood`) and look (`StoryStyle`) as words.
final storyMoods = [for (final m in StoryMood.values) m.name];
final storyLooks = [for (final s in StoryStyle.values) s.name];

/// The effects the stage plays: on the stage (lights and weather last), and on a role.
const stageEffectWords = [
  'day',
  'night',
  'light',
  'clouds',
  'rain',
  'wind',
  'snow',
  'sparkle',
  'thunder',
  'rainbow',
];
const figureEffectWords = [
  'bow',
  'stretch',
  'squash',
  'tilt',
  'shake',
  'wobble',
  'hop',
  'fall over',
  'grow',
  'shrink',
  'rest',
];

/// The lights and weather a scene starts with (Decision 17: today's kinds).
const weatherWords = ['day', 'night', 'clouds', 'rain', 'snow', 'wind'];

Map<String, Map<String, Object?>> _stepFields() => {
      'action': PortableSchema.choice(stepActions),
      'who': PortableSchema.text,
      'text': PortableSchema.text,
      'x': PortableSchema.number,
      'y': PortableSchema.number,
      'side': PortableSchema.choice(stepSides),
      'seconds': PortableSchema.number,
      'amount': PortableSchema.number,
    };

/// A step inside a together group: without the staging fields `to` and `strength`, which
/// would take the answer's grammar past what Anthropic's structured outputs compile (plan
/// writer-looks, T3).
final partSchema = PortableSchema.object(_stepFields());

/// A step of a scene: one of [stepActions], or [togetherAction] with its [partSchema]s.
final stepSchema = PortableSchema.object({
  ..._stepFields(),
  ...stagingStepFields(),
  'action': PortableSchema.choice([...stepActions, togetherAction]),
  'parts': PortableSchema.list(partSchema),
});

final startSchema = PortableSchema.object({
  'role': PortableSchema.text,
  'figure': PortableSchema.text,
  'x': PortableSchema.number,
  'y': PortableSchema.number,
  'size': PortableSchema.number,
  'looks': PortableSchema.choice(roleLooks),
});

final sceneSchema = PortableSchema.object({
  'scene': PortableSchema.integer,
  'id': PortableSchema.text,
  'place': PortableSchema.text,
  ...stagingSceneFields(),
  'journey': PortableSchema.boolean,
  'start': PortableSchema.list(startSchema),
  'steps': PortableSchema.list(stepSchema),
  'stageWish': PortableSchema.text,
});

final castSchema = PortableSchema.object({
  'role': PortableSchema.text,
  'name': PortableSchema.text,
  'figure': PortableSchema.text,
  'voice': PortableSchema.choice(roleVoices),
});

final outlineSchema = PortableSchema.object({
  'scene': PortableSchema.integer,
  'id': PortableSchema.text,
  'place': PortableSchema.text,
  'summary': PortableSchema.text,
});

/// The whole answer: a written story, or a change round's (the new outline and only the
/// changed and new scenes).
final storySchema = PortableSchema.object({
  'title': PortableSchema.text,
  'mood': PortableSchema.choice(storyMoods),
  'look': PortableSchema.choice(storyLooks),
  ...stagingStoryFields(),
  'outline': PortableSchema.list(outlineSchema),
  'cast': PortableSchema.list(castSchema),
  'scenes': PortableSchema.list(sceneSchema),
});

/// The stage effect a word or free text names (English or German), the exact words first; null
/// for one the stage has no kind for (a shaking stage stays free text).
StageEffectKind? stageEffectOf(String effect) {
  final text = effect.trim().toLowerCase();
  for (final kind in StageEffectKind.values) {
    if (text == kind.name && stageEffectWords.contains(kind.name)) return kind;
  }
  return switch (text) {
    _ when RegExp(r'rainbow|regenbogen').hasMatch(text) =>
      StageEffectKind.rainbow,
    _ when RegExp(r'thunder|lightning|gewitter|blitz|donner').hasMatch(text) =>
      StageEffectKind.thunder,
    _ when RegExp(r'shak|wackel|beb').hasMatch(text) => null,
    _ when RegExp(r'night|dark|nacht|dunkel|evening|abend').hasMatch(text) =>
      StageEffectKind.night,
    _
        when RegExp(r'\bday\b|morning|sunrise|tag\b|morgen|sonne|sun')
            .hasMatch(text) =>
      StageEffectKind.day,
    _ when RegExp(r'rain|regen').hasMatch(text) => StageEffectKind.rain,
    _ when RegExp(r'snow|schnee').hasMatch(text) => StageEffectKind.snow,
    _ when RegExp(r'wind|storm|sturm|breeze').hasMatch(text) =>
      StageEffectKind.wind,
    _ when RegExp(r'cloud|wolke|fog|nebel').hasMatch(text) =>
      StageEffectKind.clouds,
    _ when RegExp(r'spotlight|light|licht|glow|leucht').hasMatch(text) =>
      StageEffectKind.light,
    _
        when RegExp(r'sparkle|glitter|glitz|magic|zauber|funkel|star|stern')
            .hasMatch(text) =>
      StageEffectKind.sparkle,
    _ => null,
  };
}

/// The lasting stage effects a free text names ("rain and wind" → rain, wind), in the order of
/// [StageEffectKind]; empty when it names none.
List<StageEffectKind> lastingEffectsIn(String text) {
  final lower = text.toLowerCase();
  return [
    for (final (kind, words) in [
      (StageEffectKind.night, r'\bnight|nacht|dark|dunkel'),
      (StageEffectKind.day, r'\bday\b|\btag\b|\bsun|sonne'),
      (StageEffectKind.light, r'\blight|licht|lamp|lampe'),
      (StageEffectKind.rain, r'\brain(?!bow)|\bregen(?!bogen)|\bregn'),
      (StageEffectKind.wind, r'\bwind(?!ow)|\bstorm|\bsturm|\bbreeze'),
      (StageEffectKind.clouds, r'\bcloud|wolke|\bfog\b|nebel'),
      (StageEffectKind.snow, r'\bsnow|schnee'),
      (StageEffectKind.rainbow, r'rainbow|regenbogen'),
    ])
      if (RegExp(words).hasMatch(lower)) kind,
  ];
}

/// The end steps of a free-text stage effect that ends lasting weather ("rain stops", "der Regen
/// hört auf"), one per weather kind named in a clause that says it ends, and the [rest]: the
/// other clauses, which may start something ("rain stops, sun shines": the sun). Without such a
/// clause no ends, and the whole effect as the rest.
({List<StageEffectEnd> ends, String rest}) stageEffectEndsOf(String effect) {
  final ending = RegExp(
      r"\bstop|\bends\b|\bendet\b|\b(is|are|'s) (over|gone)\b|"
      r'\bgoes away\b|\bgo away\b|\bclears?\b|hört\s+(\w+\s+)?auf\b|aufhör|vorbei|'
      r'\b(zieht|ziehen|ist|sind)\s+(\w+\s+)?weg\b');
  final ends = <StageEffectEnd>[];
  final rest = <String>[];
  for (final clause in effect
      .toLowerCase()
      .split(RegExp(r'[,;.]|\band\b|\bund\b|\bthen\b|\bdann\b'))) {
    if (!ending.hasMatch(clause)) {
      if (clause.trim().isNotEmpty) rest.add(clause.trim());
      continue;
    }
    for (final (kind, words) in [
      (StageEffectKind.rain, r'\brain(?!bow)|\bregen(?!bogen)|\bregn'),
      (StageEffectKind.snow, r'\bsnow|schnee'),
      (StageEffectKind.wind, r'\bwind(?!ow)|\bstorm|\bsturm|\bbreeze'),
      (StageEffectKind.clouds, r'\bcloud|wolke|\bfog\b|nebel'),
    ]) {
      if (RegExp(words).hasMatch(clause) && !ends.any((e) => e.kind == kind)) {
        ends.add(StageEffectEnd(kind));
      }
    }
  }
  return ends.isEmpty
      ? (ends: const [], rest: effect)
      : (ends: ends, rest: rest.join(', '));
}

/// The figure effect a word or free text on a role names (English or German), the exact words
/// first; null for others.
FigureEffectKind? figureEffectOf(String effect) {
  final text = effect.trim().toLowerCase();
  if (text == 'fall over' || text == 'fallover') {
    return FigureEffectKind.fallOver;
  }
  for (final kind in FigureEffectKind.values) {
    if (text == kind.name.toLowerCase()) return kind;
  }
  return switch (text) {
    _
        when RegExp(r'\brest\b|ruhe|steht wieder|stands up|gets up')
            .hasMatch(text) =>
      FigureEffectKind.rest,
    _ when RegExp(r'bow|verbeug').hasMatch(text) => FigureEffectKind.bow,
    _ when RegExp(r'fall|fäll|umkipp|tumble|stolper').hasMatch(text) =>
      FigureEffectKind.fallOver,
    _ when RegExp(r'stretch|streck|reck').hasMatch(text) =>
      FigureEffectKind.stretch,
    _ when RegExp(r'squash|squish|duck|zusammen|quetsch').hasMatch(text) =>
      FigureEffectKind.squash,
    _ when RegExp(r'tilt|lean|neig|kipp').hasMatch(text) =>
      FigureEffectKind.tilt,
    _ when RegExp(r'shake|shiver|trembl|zitter|schüttel').hasMatch(text) =>
      FigureEffectKind.shake,
    _ when RegExp(r'wobble|wackel|wobbel').hasMatch(text) =>
      FigureEffectKind.wobble,
    _ when RegExp(r'hop|jump|spring|hüpf').hasMatch(text) =>
      FigureEffectKind.hop,
    _ when RegExp(r'shrink|small|klein|schrumpf').hasMatch(text) =>
      FigureEffectKind.shrink,
    _ when RegExp(r'grow|big|groß|wächst|wachs').hasMatch(text) =>
      FigureEffectKind.grow,
    _ => null,
  };
}

/// The word of a figure effect [kind] in this format.
String figureEffectWord(FigureEffectKind kind) =>
    kind == FigureEffectKind.fallOver ? 'fall over' : kind.name;
