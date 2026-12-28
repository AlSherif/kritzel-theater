// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../../ai_wishes/ai_wishes_model.dart' show AiWishKind;
import '../../../script/script.dart';
import 'staging_format.dart' show lightKindWords;
import 'staging_mapping.dart';
import 'story_llm_answer.dart';
import 'story_llm_format.dart';

// The writer's effect steps in format 3 (plan effects-round-2, T10): the text is read by the
// theater's effect vocabulary (`resolveEffect`, ADR-0030), so the writer, the mapper and the
// stage share one word list. What the words say beyond the id (strength, speed, place, a tint,
// a source, settings) goes into the step; an unread word stays in the step's `more` setting
// and is reported; an unknown id is kept and reported; a steady state is a look.

/// What an effect step maps to: the [steps], or a steady [state] (a time look) the caller folds
/// into the scene's look before its first line or plays as a look step later.
typedef MappedEffect = ({List<TimelineStep> steps, LookId? state});

/// The strength of a step: its staging field `soft`/`strong` first, then the words, then the
/// default.
double _strengthOf(String? field, double? words) => switch (field) {
      'soft' => 0.3,
      'strong' => 0.9,
      _ => words ?? ScriptLimits.defaultEffectStrength,
    };

/// Where wind and rain blow, in degrees clockwise from "to the right" (the step's side or a
/// place word: toward it).
double? _degreesOf(String? word) => switch (word) {
      'right' => 0,
      'bottom' => 90,
      'left' => 180,
      'top' => 270,
      _ => null,
    };

String? _oppositeOf(String? word) => switch (word) {
      'right' => 'left',
      'left' => 'right',
      'top' => 'bottom',
      'bottom' => 'top',
      _ => word,
    };

StageSide? _sideOf(String? word) => switch (word) {
      'left' => StageSide.left,
      'right' => StageSide.right,
      _ => null,
    };

/// The camel-case word of an unknown id segment (`sand-storm` → `sandStorm`), so it can pass
/// the AI wishes' privacy filter as an id.
String _wishWord(String segment) {
  final words = segment.split(RegExp(r'[-_\s]+'))
    ..removeWhere((w) => w.isEmpty);
  return [
    for (final (i, w) in words.indexed)
      i == 0 ? w : '${w[0].toUpperCase()}${w.substring(1)}',
  ].join();
}

/// Reports what [resolved] couldn't read: an unknown id (its unread segment) as an `effect`
/// wish, each unread word as an `effectTail` wish.
void _report(
    ResolvedEffect resolved, StagingReport report, void Function(String) need) {
  var tail = resolved.unknownTail;
  switch (resolved.how) {
    case ResolvedHow.unknownCategory:
      need('an effect id of a category the stage has no kind for');
      report.wish(AiWishKind.effect, _wishWord(resolved.id.category));
      tail = [
        for (final w in tail)
          if (w != resolved.id.id) w
      ];
    case ResolvedHow.stem || ResolvedHow.categoryDefault when tail.isNotEmpty:
      need('an effect id the stage plays by a nearer one');
      report.wish(AiWishKind.effect, _wishWord(tail.first));
      tail = tail.skip(1).toList();
    default:
      break;
  }
  for (final word in tail) {
    report.wish(AiWishKind.effectTail, _wishWord(word));
  }
  if (tail.isNotEmpty) need('an effect word the stage does not read');
}

final _fromWord = RegExp(r'\bfrom[: ]\s*([\p{L}][\p{L}\d_-]*)',
    caseSensitive: false, unicode: true);
final _kelvinWord = RegExp(r'(?<![\w:.])(?:kelvin[: ]\s*)?(\d{4,5})\s?k\b',
    caseSensitive: false);

/// A light's [text] with its source and warmth as the vocabulary reads them (plan
/// writer-lights): `from <role>`, `from <a light of the place>`, `from scene` and `from sky`
/// name the light's source (a side stays the setting `from`: left, right, above), and `2800K`
/// (also after "kelvin") is `kelvin:2800`.
String _lightWordsOf(String text, StagingScene scene) =>
    text.replaceAllMapped(_fromWord, (m) {
      final word = m[1]!;
      final lower = word.toLowerCase();
      return scene.isRole(lower) ||
              lower == 'scene' ||
              lower == 'sky' ||
              lightKindWords.contains(lower) ||
              scene.lightKinds.any((k) => k.toLowerCase() == lower)
          ? 'lightsource:$word'
          : m[0]!;
    }).replaceAllMapped(_kelvinWord, (m) => 'kelvin:${m[1]}');

/// [text] resolved; a light's words are read as a light's ([_lightWordsOf]), any other
/// effect's stay as written ("figure:smoke from fire" names no light source).
ResolvedEffect? _resolved(
    String text, EffectVocabulary vocabulary, StagingScene scene) {
  final plain = resolveEffect(text, vocabulary);
  if (plain == null || plain.id.category != 'light') return plain;
  final asLight = _lightWordsOf(text, scene);
  return asLight == text ? plain : resolveEffect(asLight, vocabulary) ?? plain;
}

/// What a directed light (a `LightStep`) can't hold: a source kind with its own colour and
/// shape, a Kelvin, a radius, a side or a beam's width. Such a light stays a light effect.
bool _needsLightEffect(EffectId id, EffectSettings settings) =>
    const {'light:torch', 'light:cool', 'light:lightning'}
        .any((kind) => id.id == kind || id.id.startsWith('$kind:')) ||
    const ['kelvin', 'radius', 'from', 'beam'].any(settings.values.containsKey);

/// The steps an `effect` step stands for in [scene]: on a role ([role]; null for the stage).
/// A text no effect reads goes to [wishes] (the stage wish) and is reported; on a role it plays
/// a wiggle.
MappedEffect effectStepsOf(DraftStep step,
    {required RoleId? role,
    required StagingScene scene,
    required String where,
    required List<String> wishes,
    required void Function(String) need}) {
  final request = scene.request;
  final report = scene.report;
  final vocabulary = request.effects;
  final text = step.text.trim();
  if (role == null) {
    if (variantEffectOf(text, request.looks) case (final kind, final v)?) {
      return (steps: [StageEffectStep(kind, variant: v)], state: null);
    }
  }
  // "rain stops, sun shines": what ends ends, what the rest names starts.
  final (:ends, :rest) = role == null
      ? stageEffectEndsOf(text, vocabulary)
      : (ends: const <StageEffectEnd>[], rest: text);
  if (rest.trim().isEmpty) return (steps: ends, state: null);
  // The format's own wiggle (an action too) stays one.
  if (role != null &&
      RegExp(r'^(wiggles?|wackelt?)$').hasMatch(rest.trim().toLowerCase())) {
    return (steps: [WiggleStep(role)], state: null);
  }
  final read = _resolved(rest, vocabulary, scene);
  // An effect on a figure named for the whole stage ("the stage shakes") has no role to play
  // on: it is a wish.
  final resolved =
      role == null && read?.entry?.on == EffectPlace.figure ? null : read;
  if (resolved == null) {
    need(role == null
        ? 'a stage effect the stage has no kind for'
        : 'an effect on a figure the stage has no kind for');
    report.wish(AiWishKind.effect, null);
    wishes.add(text);
    return (steps: [...ends, if (role != null) WiggleStep(role)], state: null);
  }
  _report(resolved, report, need);
  final entry = resolved.entry;
  if (entry != null && entry.isState) {
    return (steps: ends, state: entry.state);
  }
  // The settings: the source becomes the step's, an over-long tail goes to the stage wish.
  final values = {...resolved.settings.values};
  LightTarget? source;
  if (values.remove('source') case final String word) {
    source = switch (word) {
      'scene' => AmbientSource.scene,
      'sky' => AmbientSource.sky,
      _ => targetOf(word, 0, 0, scene, where: where),
    };
  }
  // "beam visible" names the shape too (the word before a setting's value is its name).
  if (values['beam'] == 'visible' &&
      entry?.id.category == 'light' &&
      !values.containsKey('shape')) {
    values['shape'] = 'beam';
  }
  if (values[EffectSettings.more] case final String more
      when !EffectSettings.isWellFormedValue(EffectSettings.more, more)) {
    values.remove(EffectSettings.more);
    wishes.add(text);
  }
  values.removeWhere((name, value) =>
      !EffectSettings.isWellFormedName(name) ||
      !EffectSettings.isWellFormedValue(name, value));
  final settings = EffectSettings(values);
  final strength = _strengthOf(step.strength, resolved.strength);
  Duration? duration(Duration? fallback) => step.seconds > 0
      ? Duration(milliseconds: (step.seconds * 1000).round())
      : resolved.speed != null && fallback != null
          ? fallback * resolved.speed!
          : null;
  final side = switch (step.side) {
    null || 'none' || '' => resolved.place,
    final word => word,
  };
  final at = step.x > 0 || step.y > 0
      ? StagePoint(
          step.x.clamp(0.0, 1.0).toDouble(), step.y.clamp(0.0, 1.0).toDouble())
      : resolved.place == 'middle'
          ? const StagePoint(0.5, 0.5)
          : null;
  // The id as written, but a burst the stage plays for a nearer id (`magic` → `magic:sparkle`,
  // `weather:thunderclap` → `weather:thunder`) under its own id: the script's timing knows
  // bursts by id and must agree with the stage.
  final id = entry != null &&
          StageEffectStep.isBurstEffect(entry.id) &&
          !StageEffectStep.isBurstEffect(resolved.id)
      ? entry.id
      : resolved.id;
  if (entry?.on == EffectPlace.figure && role != null) {
    return (
      steps: [
        FigureEffectStep(role, id,
            strength: strength,
            direction: _sideOf(side),
            duration: duration(TimingDefaults.figureEffects[entry!.id.id]),
            settings: settings),
      ],
      state: null
    );
  }
  // A light's beam from a source onto a role or a second target is a directed light.
  final to = role != null
      ? RoleTarget(role)
      : step.to.trim().isEmpty
          ? null
          : targetOf(step.to, step.x, step.y, scene, where: where);
  if (entry != null &&
      entry.id.category == 'light' &&
      settings.word('shape') == 'beam' &&
      source != null &&
      source is! AmbientSource &&
      to != null &&
      !_needsLightEffect(id, settings)) {
    // A beam from a placed source onto a target is a directed light; from `scene` or `sky`
    // it stays a light effect, which shines it from above (a directed light needs a place).
    return (
      steps: [
        ...ends,
        LightStep(source, to,
            colour: LookId(settings.word('tint') ?? 'warm'),
            strength: strength < 0.45
                ? LookStrength.soft
                : strength > 0.75
                    ? LookStrength.strong
                    : LookStrength.normal,
            flicker: switch (settings.word('flicker')) {
              null || 'none' => null,
              final f => LookId(f),
            },
            edge: switch (settings.word('edge')) {
              null => null,
              final e => LookId(e),
            }),
      ],
      state: null
    );
  }
  return (
    steps: [
      ...ends,
      StageEffectStep(id,
          target: role,
          strength: strength,
          at: at,
          // A passing shadow comes from the side the writer names, so it goes the other way.
          direction: _degreesOf(id.startsWith(EffectIds.shadowPassing)
              ? _oppositeOf(side)
              : side),
          duration: duration(null),
          variant: resolved.variant,
          source: source,
          settings: settings),
    ],
    state: null
  );
}

/// The end steps an `end` step's text names; none for a state (it lasts until another one:
/// ending it would end everything else); every lasting effect when it names nothing.
List<TimelineStep> effectEndStepsOf(String text, EffectVocabulary vocabulary) {
  final ends = effectEndsIn(text, vocabulary);
  if (ends.isNotEmpty) return ends;
  final named = resolveEffect(text, vocabulary)?.entry;
  return named != null && named.isState ? const [] : const [StageEffectEnd()];
}

/// The time look a scene's look word names as a steady state (`time:evening`, `evening`,
/// `dark:room`), read by [vocabulary]; null for a word that is no state.
LookId? stateOf(String word, EffectVocabulary vocabulary) {
  final resolved = resolveEffect(word, vocabulary);
  if (resolved == null ||
      resolved.how == ResolvedHow.categoryDefault ||
      resolved.unknownTail.isNotEmpty) {
    return null;
  }
  return resolved.entry?.state;
}

// ---------------------------------------------------------------------------------------------
// Writing back (a change round sends the current story).

String _strengthWord(double strength) => strength <= 0.35
    ? ' soft'
    : strength >= 0.85
        ? ' strong'
        : '';

String _settingsWords(EffectSettings settings) => [
      for (final MapEntry(:key, :value) in settings.values.entries)
        if (key != EffectSettings.more) ' $key:$value',
      if (settings.word(EffectSettings.more) case final more?) ' $more',
    ].join();

/// A figure effect's text in the answer: its id, a strength word and its settings.
String figureEffectAsAnswer(FigureEffectStep step) =>
    '${step.effect.id}${_strengthWord(step.strength)}'
    '${_settingsWords(step.settings)}';

/// A stage effect's text in the answer: its variant id, or its id, a strength word, its source
/// (`lightsource:<word>`) and its settings.
String stageEffectAsAnswer(
        StageEffectStep step, String Function(LightTarget) targetWord) =>
    step.variant?.id ??
    '${step.effect.id}${_strengthWord(step.strength)}'
        '${step.source == null ? '' : ' lightsource:${targetWord(step.source!)}'}'
        '${_settingsWords(step.settings)}';

/// An end step's text in the answer.
String effectEndAsAnswer(StageEffectEnd end) =>
    end.effect?.id ?? end.category ?? 'all';
