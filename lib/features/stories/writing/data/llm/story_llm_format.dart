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
// staging fields and the lighting steps come from `staging_format.dart`. Version 3 (plan
// effects-round-2, T10) names effects by the theater's open ids (ADR-0030): the menu comes from
// the effect vocabulary in the request, the old words are its aliases; no schema change.
// Version 4 (plan writer-pipeline; ADR-0038, decision 4) is the stager's: a `say` step's `text`
// is the number of a line of the play ("L4", `line_references.dart` fills in the words), under
// the stager's instructions (`stageInstructions`); no schema change (a field of its own would
// grow the grammar the structured output is held to). The single call that types its lines
// (version 3's meaning) stays as the fallback until plan 11.

/// The version of this format (what the model is asked and answers); stored nowhere, raised
/// when the schema or the meaning of a field changes (the eval's records name it).
const storyLlmFormatVersion = 4;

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

/// The stage effect a variant's renderer belongs to (`lightning.forked` → the thunder; plan
/// effects-round-2, T4: the ids the v5 → v6 migration writes).
const variantEffectIds = {
  'sparkle': EffectIds.magicSparkle,
  'rain': EffectIds.weatherRain,
  'wind': EffectIds.weatherWind,
  'clouds': EffectIds.weatherClouds,
  'snow': EffectIds.weatherSnow,
  'thunder': EffectIds.weatherThunder,
  'rainbow': EffectIds.weatherRainbow,
};

/// The words of a clause that says something ends ("the rain stops", "der Regen hört auf").
final _ending = RegExp(r"\bstop|\bends\b|\bendet\b|\b(is|are|'s) (over|gone)\b|"
    r'\bgoes away\b|\bgo away\b|\bclears?\b|hört\s+(\w+\s+)?auf\b|aufhör|vorbei|'
    r'\b(zieht|ziehen|ist|sind)\s+(\w+\s+)?weg\b');

final _clauses = RegExp(r'[,;.]|\band\b|\bund\b|\bthen\b|\bdann\b');

/// The end step a text naming a lasting effect stands for, read by [vocabulary]: a bare
/// category (`weather`, `das Wetter`) ends the category, a known effect its definition and the
/// ones below it, a change of light (`night`, `transition:sunset`) the change in progress;
/// null for a text that names no lasting effect (a state or nothing known).
StageEffectEnd? effectEndOf(String text, EffectVocabulary vocabulary) {
  final resolved = resolveEffect(text, vocabulary);
  final entry = resolved?.entry;
  if (resolved == null || entry == null) return null;
  if (entry.isState) return null;
  if (entry.id.category == 'transition') {
    return const StageEffectEnd(category: 'transition');
  }
  if (resolved.how == ResolvedHow.categoryDefault ||
      entry.id.segments.length == 1) {
    return StageEffectEnd(category: entry.id.category);
  }
  return StageEffectEnd(effect: entry.id);
}

/// The end steps of a free-text stage effect that ends lasting effects ("rain stops", "der
/// Regen hört auf"), one per effect [vocabulary] reads in a clause that says it ends, and the
/// [rest]: the other clauses, which may start something ("rain stops, sun shines": the sun).
/// Without such a clause no ends, and the whole effect as the rest.
({List<StageEffectEnd> ends, String rest}) stageEffectEndsOf(
    String effect, EffectVocabulary vocabulary) {
  final ends = <StageEffectEnd>[];
  final rest = <String>[];
  for (final clause in effect.toLowerCase().split(_clauses)) {
    if (!_ending.hasMatch(clause)) {
      if (clause.trim().isNotEmpty) rest.add(clause.trim());
      continue;
    }
    final end = effectEndOf(clause.replaceAll(_ending, ' '), vocabulary);
    if (end != null &&
        !ends
            .any((e) => e.effect == end.effect && e.category == end.category)) {
      ends.add(end);
    }
  }
  return ends.isEmpty
      ? (ends: const [], rest: effect)
      : (ends: ends, rest: rest.join(', '));
}

/// The end steps an `end` step's text names ("weather:rain", "rain and wind", "light", "all"):
/// one per clause [vocabulary] reads as a lasting effect or category; empty when it names none
/// (the caller ends everything).
List<StageEffectEnd> effectEndsIn(String text, EffectVocabulary vocabulary) {
  final ends = <StageEffectEnd>[];
  for (final clause in text.toLowerCase().split(_clauses)) {
    if (clause.trim().isEmpty) continue;
    final end = effectEndOf(clause, vocabulary);
    if (end != null &&
        !ends
            .any((e) => e.effect == end.effect && e.category == end.category)) {
      ends.add(end);
    }
  }
  return ends;
}
