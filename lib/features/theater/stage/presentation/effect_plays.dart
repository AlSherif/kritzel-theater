// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories_model.dart'
    show
        EffectId,
        EffectIds,
        EffectSettings,
        FigureEffectStep,
        LightTarget,
        LookId,
        PointTarget,
        RoleTarget,
        ScriptLimits,
        StageEffectStep,
        resolveEffect;

import '../../looks/looks.dart' show DefinitionAxis, LookCatalog;

// What a stored effect step plays (plan effects-round-2, T8; ADR-0030): the step's id resolved
// with the script's one resolver over the theater's definitions, then the definition's renderer
// parts with the step's strength, length and settings, the variant a detail or the strength
// picks, and the key each lasting part replaces. `StageEffectPlayer` plays the plan.

/// One renderer part an effect plays: the [renderer] (`rain`, `light`, `timeChange`, `bow` …),
/// its [variant] (the step's, a detail's, the part's own, or one the strength picks; null: the
/// scene's or the renderer's default), its [strength] (0..1), the part's other parameters
/// ([params]: `preset`, `to`, `via`, `blend`, `away` …) and the [key] of what it replaces (a new
/// lasting part replaces the one playing under the same key).
final class EffectPart {
  const EffectPart({
    required this.renderer,
    required this.strength,
    required this.key,
    this.variant,
    this.params = const {},
  });

  final String renderer;
  final double strength;
  final String key;
  final LookId? variant;
  final Map<String, Object?> params;

  /// The word parameter [name]; null when it is none.
  String? word(String name) => switch (params[name]) {
        final String w => w,
        _ => null,
      };
}

/// What one effect step plays: the definition reached ([id]; the written id when nothing
/// resolved but a fallback played), its [parts], the [settings] (the step's stored ones over the
/// words read, the declared defaults below them), the time a steady state sets ([state]),
/// whether its parts last until an end ([lasting]), how long it plays ([length]; for a change of
/// light: how long the change takes) and the [place] and [speed] its words named.
final class EffectPlan {
  const EffectPlan({
    required this.id,
    required this.parts,
    required this.settings,
    required this.lasting,
    this.state,
    this.length,
    this.place,
    this.speed,
    this.unknownTail = const [],
  });

  final EffectId id;
  final List<EffectPart> parts;
  final EffectSettings settings;
  final bool lasting;
  final LookId? state;
  final Duration? length;
  final String? place;
  final double? speed;
  final List<String> unknownTail;

  /// The effect's preset for the tint rules: a light id's first two segments (`light:candle`);
  /// null for a bare `light` and for other categories.
  String? get preset => id.category == 'light' && id.segments.length >= 2
      ? '${id.segments[0]}:${id.segments[1]}'
      : null;
}

/// The variant a renderer's soft (strength under 0.45) and strong (0.8 and above) plays pick
/// when nothing names one (Outcome 2: "strength picks a weather variant when none is named").
const Map<String, (String soft, String strong)> strengthVariants = {
  'rain': ('rain.drizzle', 'rain.downpour'),
  'snow': ('snow.light', 'snow.heavy'),
  'clouds': ('clouds.fluffy', 'clouds.rain'),
  'thunder': ('lightning.sheet', 'lightning.forked'),
};

/// The variant renderer of a part's renderer (a hail stream is a rain recipe, thunder draws
/// lightning).
String variantRendererOf(String renderer) => switch (renderer) {
      'thunder' => 'lightning',
      'hail' => 'rain',
      _ => renderer,
    };

/// The renderer that draws the variants of [family] (`lightning` → `thunder`); null for none.
String? _rendererOfFamily(String family) => switch (family) {
      'lightning' => 'thunder',
      'rain' || 'snow' || 'clouds' || 'rainbow' => family,
      _ => null,
    };

/// What the stage effect [step] plays by [catalog]'s definitions; null when nothing in its id
/// names an effect (an unknown category: kept in the story, not played).
EffectPlan? planStageEffect(StageEffectStep step, LookCatalog catalog) => _plan(
      step.effect,
      step.settings,
      strength: step.strength,
      variant: step.variant,
      duration: step.duration,
      target: step.target == null ? null : RoleTarget(step.target!),
      at: step.at == null ? null : PointTarget(step.at!),
      catalog: catalog,
    );

/// What the figure effect [step] plays by [catalog]'s definitions; null for none.
EffectPlan? planFigureEffect(FigureEffectStep step, LookCatalog catalog) =>
    _plan(step.effect, step.settings,
        target: RoleTarget(step.role),
        strength: step.strength,
        duration: step.writtenDuration,
        catalog: catalog,
        figure: true);

EffectPlan? _plan(
  EffectId written,
  EffectSettings stored, {
  required double strength,
  required LookCatalog catalog,
  LookId? variant,
  Duration? duration,
  LightTarget? target,
  LightTarget? at,
  bool figure = false,
}) {
  final vocabulary = catalog.effects;
  if (vocabulary.entries.isEmpty) {
    return _fallback(written, stored,
        strength: strength, variant: variant, duration: duration);
  }
  // The words nothing could read when the story was written may name a setting a later
  // definition knows (ADR-0030: "a later definition improves an old story").
  final more = stored.word(EffectSettings.more);
  final tail = more == null ? '' : ' $more';
  // A category that shares its name with a setting (`smoke`, `sparks`): its deeper ids read as
  // a setting's value, so an unknown one (`smoke:thick`) is read as words and plays its parent.
  final resolved = resolveEffect('${written.id}$tail', vocabulary) ??
      resolveEffect('${written.segments.join(' ')}$tail', vocabulary);
  final entry = resolved?.entry;
  if (resolved == null || entry == null) return null;
  final lineage = vocabulary.lineage(entry.id);
  final settings = <String, Object>{
    for (final e in lineage.reversed)
      for (final MapEntry(:key, :value) in e.settings.entries)
        if (value.defaultValue case final Object d?) key: d,
    ...resolved.settings.values,
    ...stored.values,
  }..remove(EffectSettings.more);
  if (entry.state != null) {
    return EffectPlan(
        id: entry.id,
        parts: const [],
        settings: EffectSettings(settings),
        lasting: false,
        state: entry.state);
  }
  Object? own(String key) {
    for (final e in lineage) {
      final v = catalog.find(DefinitionAxis.effect, e.id.id)?.json[key];
      if (v != null) return v;
    }
    return null;
  }

  final lasting = own('lasting') as bool? ?? !figure;
  final seconds = own('seconds');
  final replaces = own('replaces') as String?;
  // Precedence (ADR-0030): the step's own non-default strength, a strength word, a detail's
  // strength (owner, 2026-12-31), the part's own, the default.
  final stepStrength = strength != ScriptLimits.defaultEffectStrength
      ? strength
      : resolved.strength;
  final ownParts = catalog.effectPartsOf(entry.id);
  // A detail naming a variant of a renderer the definition doesn't play adds that renderer
  // ("a rainstorm with lightning" flashes too).
  final detail = resolved.variant;
  final families = {
    for (final p in ownParts) variantRendererOf(p['renderer']! as String)
  };
  final added = detail == null
      ? null
      : switch (detail.id.split('.').first) {
          final family when !families.contains(family) =>
            _rendererOfFamily(family),
          _ => null,
        };
  final parts = [
    for (final part in [
      ...ownParts,
      if (added != null) {'renderer': added},
    ])
      _part(part,
          stepStrength: stepStrength,
          stepVariant: variant,
          detailVariant: resolved.variant,
          replaces: replaces,
          where: target ?? at,
          region: settings['region']),
  ];
  return EffectPlan(
    id: entry.id,
    parts: parts,
    settings: EffectSettings(settings),
    lasting: lasting,
    length: duration ??
        (seconds is num
            ? Duration(
                microseconds: (seconds * 1e6 * (resolved.speed ?? 1)).round())
            : null),
    place: resolved.place,
    speed: resolved.speed,
    unknownTail: resolved.unknownTail,
  );
}

EffectPart _part(Map<String, Object?> part,
    {required double? stepStrength,
    required LookId? stepVariant,
    required LookId? detailVariant,
    required String? replaces,
    required LightTarget? where,
    required Object? region}) {
  final renderer = part['renderer']! as String;
  final family = variantRendererOf(renderer);
  bool fits(LookId? v) => v != null && v.id.startsWith('$family.');
  final partStrength = part['strength'];
  final strength = (stepStrength ??
          (partStrength is num ? partStrength.toDouble() : null) ??
          ScriptLimits.defaultEffectStrength)
      .clamp(0.0, 1.0);
  final partVariant =
      part['variant'] is String ? LookId(part['variant']! as String) : null;
  final pair = strengthVariants[renderer];
  final picked = pair == null
      ? null
      : strength < 0.45
          ? LookId(pair.$1)
          : strength >= 0.8
              ? LookId(pair.$2)
              : null;
  final variant = fits(stepVariant)
      ? stepVariant
      : fits(detailVariant)
          ? detailVariant
          : partVariant ?? picked;
  var key = replaces ?? renderer;
  // Cast shadows (forced or switched off) and looming shadows key by their role, or every
  // figure (plan shadows): a per-role one and the one for all lie side by side.
  if (renderer == 'castShadow' || renderer == 'loomingShadow') {
    key = '$key@${switch (where) {
      RoleTarget(:final role) => 'role:${role.value}',
      _ => 'all',
    }}';
  }
  // Fires and materials key by where they are: two figures may burn at once, and sparkles around
  // one and bubbles around another play together. A figure has one trail.
  if (renderer == 'fire' || renderer == 'material') {
    if (renderer == 'material') {
      key = part['form'] == 'trail' ? 'trail' : '${part['material']}';
    }
    key = '$key@${switch (where) {
      RoleTarget(:final role) => 'role:${role.value}',
      PointTarget(:final at) => 'point:${at.x},${at.y}',
      _ => 'stage',
    }}';
  }
  // Each particle preset has its own stream: a throw of confetti doesn't end the stars.
  if (renderer == 'particles') key = '$key@${part['preset']}';
  // A shadow area keys by where it lies, so up to three lie at once (isaqb H3).
  if (renderer == 'wash') {
    key = '$key@${switch (where) {
      RoleTarget(:final role) => 'role:${role.value}',
      PointTarget(:final at) => 'point:${at.x},${at.y}',
      _ => 'region:${region ?? 'ground'}',
    }}';
  }
  return EffectPart(
    renderer: renderer,
    strength: strength,
    key: key,
    variant: variant,
    params: {
      for (final MapEntry(:key, :value) in part.entries)
        if (key != 'renderer' && key != 'variant' && key != 'strength')
          key: value,
    },
  );
}

/// Without the theater's definitions (the empty catalog: the renderers' defaults, ADR-0028) the
/// ids of format v5 still play their renderers, by their known prefix.
EffectPlan? _fallback(EffectId id, EffectSettings settings,
    {required double strength, LookId? variant, Duration? duration}) {
  for (final (prefix, renderer, params, lasting) in _fallbacks) {
    if (!id.startsWith(prefix)) continue;
    return EffectPlan(
      id: prefix,
      parts: [
        EffectPart(
            renderer: renderer,
            strength: strength.clamp(0.0, 1.0),
            key: renderer == 'timeChange' ? 'transition' : renderer,
            variant: variant != null &&
                    variant.id.startsWith('${variantRendererOf(renderer)}.')
                ? variant
                : null,
            params: params),
      ],
      settings: settings,
      lasting: lasting,
      length: duration,
    );
  }
  return null;
}

const _fallbacks = <(EffectId, String, Map<String, Object?>, bool)>[
  (EffectIds.magicSparkle, 'sparkle', {}, false),
  (EffectIds.dayToNight, 'timeChange', {'to': 'night'}, true),
  (EffectIds.nightToDay, 'timeChange', {'to': 'day'}, true),
  (EffectIds.light, 'light', {}, true),
  (EffectIds.weatherRain, 'rain', {}, true),
  (EffectIds.weatherWind, 'wind', {}, true),
  (EffectIds.weatherClouds, 'clouds', {}, true),
  (EffectIds.weatherSnow, 'snow', {}, true),
  (EffectIds.weatherThunder, 'thunder', {}, false),
  (EffectIds.weatherRainbow, 'rainbow', {}, true),
  (EffectIds.figureBow, 'bow', {}, false),
  (EffectIds.figureStretch, 'stretch', {}, false),
  (EffectIds.figureSquash, 'squash', {}, false),
  (EffectIds.figureTilt, 'tilt', {}, false),
  (EffectIds.figureShake, 'shake', {}, false),
  (EffectIds.figureWobble, 'wobble', {}, false),
  (EffectIds.figureHop, 'hop', {}, false),
  (EffectIds.figureFallOver, 'fallOver', {}, false),
  (EffectIds.figureGrow, 'grow', {}, false),
  (EffectIds.figureShrink, 'shrink', {}, false),
  (EffectIds.figureRest, 'rest', {}, false),
  (EffectIds.figureFloat, 'float', {}, false),
];
