// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories_model.dart'
    show
        EffectCategory,
        EffectDetail,
        EffectEntry,
        EffectId,
        EffectPlace,
        EffectSettingSpec,
        EffectVocabulary,
        LookId;

import 'effect_materials.dart' show pairAliasesKey;
import 'look_definition.dart';

// The effect definitions (plan effects-round-2, T7; ADR-0030): `assets/theater/looks/effects.json`
// holds the categories and one definition per effect id (axis `effect`); the steady states'
// entries come from the times' `tags` and `aliases` (isaqb H1). The theater reads them as the
// script's `EffectVocabulary`, the one word list of the writer's mapper and the stage. Pure Dart.

/// The renderers an effect definition's `plays` part may name, each with the settings it reads
/// (a definition naming another renderer is skipped with a note; a declared setting no renderer
/// of its parts reads is a broken definition in the tests). The existing renderers, the figure
/// moves and the new `light`, `timeChange`, `leaves`, `hail` and `float` (plan effects-round-2,
/// Decision 9).
const Map<String, Set<String>> effectRenderers = {
  'sparkle': {'tint'},
  'clouds': {},
  'rain': {},
  'hail': {},
  'snow': {},
  'wind': {},
  'fog': {},
  'leaves': {},
  'thunder': {},
  'rainbow': {},
  'particles': {'tint'},
  'wash': {'region'},
  'light': {
    'source',
    'shape',
    'tint',
    'flicker',
    'edge',
    // Plan light-sources-and-shapes: a colour temperature, where it comes from, its reach and
    // whether its beam shows.
    'kelvin',
    'from',
    'radius',
    'beam',
  },
  // The night's stars of light (`light:star`; owner, 2026-12-30): how many, how they glow,
  // whether they light the scene, and their colour.
  'stars': {'stars', 'shine', 'starlight', 'tint'},
  'timeChange': {},
  // The shadows (plan shadows): cast shadows forced or switched off (`off`), a looming shadow
  // on the backdrop, a shadow passing across.
  'castShadow': {'source', 'length', 'edge', 'off'},
  'loomingShadow': {'size', 'shape'},
  'passingShadow': {'shape', 'height'},
  // Fire by its `form` (flames, breath, burst; plan effect-looks), and every material in every
  // form by its `material` and `form` (plan effect-forms).
  'fire': {'size', 'sparks', 'smoke', 'to'},
  'material': {'size', 'tint'},
  // The figure moves (`FigureEffectLayer`).
  'bow': {},
  'stretch': {},
  'squash': {},
  'tilt': {},
  'shake': {},
  'wobble': {},
  'hop': {},
  'fallOver': {},
  'grow': {},
  'shrink': {},
  'rest': {},
  'float': {},
};

/// The step fields a detail may set besides the declared settings (`strength`: the step's
/// strength, `EffectDetail.strength`).
const Set<String> effectStepFields = {'strength'};

/// One effect category as `effects.json` declares it: its [id] (an effect id's first segment),
/// [labels], other words for it ([aliases], per language), the id a bare id of it plays
/// ([defaultId]), whether its entries are steady states built from the times ([states]) and the
/// object as read ([json]: the light category's `tints` among its keys).
final class EffectCategoryDefinition {
  EffectCategoryDefinition({
    required this.id,
    required Map<String, String> labels,
    required Map<String, List<String>> aliases,
    required this.defaultId,
    required this.states,
    required Map<String, Object?> json,
  })  : labels = Map.unmodifiable(labels),
        aliases = Map.unmodifiable(aliases),
        json = Map.unmodifiable(json);

  final String id;
  final Map<String, String> labels;
  final Map<String, List<String>> aliases;
  final String defaultId;
  final bool states;
  final Map<String, Object?> json;

  /// The tint rules (the light category's `tints`, first match wins); empty for none.
  List<Map<String, Object?>> get tints => [
        for (final rule in json['tints'] is List ? json['tints']! as List : [])
          if (rule is Map<String, Object?>) rule,
      ];
}

/// The category [raw] as declared; null when it is broken (no id of the id form, no labels, no
/// default id of the category).
EffectCategoryDefinition? effectCategoryFrom(Object? raw) {
  if (raw is! Map<String, Object?>) return null;
  final id = raw['id'], defaultId = raw['default'], labels = raw['labels'];
  if (id is! String || id.contains(':') || !EffectId(id).wellFormed) {
    return null;
  }
  if (defaultId is! String ||
      !EffectId(defaultId).wellFormed ||
      EffectId(defaultId).category != id) {
    return null;
  }
  if (labels is! Map<String, Object?>) return null;
  final de = labels['de'], en = labels['en'];
  if (de is! String || en is! String) return null;
  return EffectCategoryDefinition(
    id: id,
    labels: {'de': de, 'en': en},
    aliases: _aliases(raw['aliases']),
    defaultId: defaultId,
    states: raw['states'] == true,
    json: raw,
  );
}

/// Checks the effect definition [d]; throws a [FormatException] when it is broken: an id not of
/// the effect id form, a `plays` part naming an unknown renderer, a wrong type.
void checkEffectDefinition(LookDefinition d) {
  final j = d.json;
  if (!EffectId(d.id).wellFormed) {
    throw FormatException('not an effect id: ${d.id}');
  }
  final plays = j['plays'];
  if (plays != null) {
    if (plays is! List) throw const FormatException('plays is no list');
    for (final part in plays) {
      final renderer = part is Map ? part['renderer'] : null;
      if (!effectRenderers.containsKey(renderer)) {
        throw FormatException('an unknown renderer: $renderer');
      }
    }
  }
  if (j['on'] case final on? when on != 'stage' && on != 'figure') {
    throw FormatException('on: $on');
  }
  if (j['lasting'] case final lasting? when lasting is! bool) {
    throw const FormatException('lasting is no boolean');
  }
  if (j['seconds'] case final s? when s is! num || s < 0 || s > 60) {
    throw FormatException('seconds: $s');
  }
  for (final key in ['settings', 'details', 'aliases']) {
    if (j[key] case final v? when v is! Map) {
      throw FormatException('$key is no object');
    }
  }
  if (j['replaces'] case final r? when r is! String) {
    throw const FormatException('replaces is no text');
  }
}

/// An effect definition's renderer parts as written (its own; a child without `plays` plays
/// its parent's, see [effectParts]).
List<Map<String, Object?>> ownParts(LookDefinition d) => [
      for (final part
          in d.json['plays'] is List ? d.json['plays']! as List : [])
        if (part is Map<String, Object?>) part,
    ];

/// The renderer parts the effect [id] plays: its own, else its nearest defined ancestor's
/// (empty when none has any). [find] gives a definition by id.
List<Map<String, Object?>> effectParts(
    EffectId id, LookDefinition? Function(String id) find) {
  for (EffectId? at = id; at != null; at = at.parent) {
    final d = find(at.id);
    if (d != null && ownParts(d).isNotEmpty) return ownParts(d);
  }
  return const [];
}

/// The script's vocabulary of the effect [categories], the effect [definitions] and the
/// [times] (each time's `tags` become steady-state entries with its labels, aliases and hint,
/// the first tag taking the aliases). [offeredOnly] (the writer's vocabulary, plan
/// light-sources-and-shapes) leaves out the settings marked `offered: false` and the setting
/// values a setting lists under `unofferedValues` (with the words that name them).
/// [unoffered] are the definitions left out of it: their aliases go to their nearest ancestor in
/// [definitions], so a word that named an effect before it moved to an unoffered one still
/// names a light (code review: "flashlight" moved from `light:lamp` to `light:torch`).
EffectVocabulary effectVocabularyFrom(List<EffectCategoryDefinition> categories,
    List<LookDefinition> definitions, List<LookDefinition> times,
    {bool offeredOnly = false, List<LookDefinition> unoffered = const []}) {
  final kept = {for (final d in definitions) d.id};
  final inherited = <String, Map<String, List<String>>>{};
  for (final d in unoffered) {
    for (EffectId? at = EffectId(d.id).parent; at != null; at = at.parent) {
      if (!kept.contains(at.id)) continue;
      final into = inherited[at.id] ??= {};
      for (final MapEntry(:key, :value)
          in _aliases(d.json['aliases']).entries) {
        (into[key] ??= []).addAll(value);
      }
      break;
    }
  }
  // A definition's own bare id wins over another one's alias of the same word: a stored `fire`
  // plays the flames, not `light:fire`, whose alias it is where the flames aren't offered.
  final bare = {
    for (final d in definitions)
      if (!d.id.contains(':')) d.id
  };
  final stateCategories = {
    for (final c in categories)
      if (c.states) c.id
  };
  return EffectVocabulary(categories: [
    for (final c in categories)
      EffectCategory(c.id,
          aliases: c.aliases, defaultId: EffectId(c.defaultId)),
  ], entries: [
    for (final d in definitions)
      _entry(d,
          offeredOnly: offeredOnly,
          moreAliases: inherited[d.id],
          taken: bare.difference({d.id})),
    for (final t in times)
      for (final (i, tag) in _words(t.json['tags']).indexed)
        if (EffectId(tag).wellFormed &&
            stateCategories.contains(EffectId(tag).category))
          EffectEntry(EffectId(tag),
              labels: t.labels,
              writerHint: t.writerHint,
              aliases: i == 0 ? _aliases(t.json['aliases']) : const {},
              state: LookId(t.id)),
  ]);
}

EffectEntry _entry(LookDefinition d,
    {bool offeredOnly = false,
    Map<String, List<String>>? moreAliases,
    Set<String> taken = const {}}) {
  final j = d.json;
  bool offered(Map<String, Object?> setting) =>
      !offeredOnly || setting['offered'] != false;
  Set<String> later(Map<String, Object?> setting) =>
      offeredOnly ? {..._words(setting['unofferedValues'])} : const {};
  return EffectEntry(
    EffectId(d.id),
    labels: d.labels,
    writerHint: d.writerHint,
    aliases: {
      for (final key in {..._map(j['aliases']).keys, ...?moreAliases?.keys})
        key: [
          for (final word in [
            ...?_aliases(j['aliases'])[key],
            ...?moreAliases?[key],
            if (!offeredOnly) ...?_aliases(j[pairAliasesKey])[key],
          ])
            if (!taken.contains(word)) word
        ],
    },
    on: j['on'] == 'figure' ? EffectPlace.figure : EffectPlace.stage,
    settings: {
      for (final MapEntry(:key, :value) in _map(j['settings']).entries)
        if (value is Map<String, Object?> && offered(value))
          key: EffectSettingSpec(
            values: [
              for (final w in _words(value['values']))
                if (!later(value).contains(w)) w
            ],
            words: {
              for (final MapEntry(key: word, value: meaning)
                  in _map(value['words']).entries)
                if (meaning is String && !later(value).contains(meaning))
                  word: meaning,
            },
            min: value['min'] is num ? value['min']! as num : null,
            max: value['max'] is num ? value['max']! as num : null,
            defaultValue: value['default'],
            hint: value['hint'] is String ? value['hint']! as String : '',
          ),
    },
    details: {
      for (final MapEntry(:key, :value) in _map(j['details']).entries)
        if (value is Map<String, Object?>)
          key: EffectDetail(
            settings: {
              for (final MapEntry(:key, :value)
                  in _map(value['settings']).entries)
                if ((value is String || value is num) &&
                    !effectStepFields.contains(key))
                  key: value!,
            },
            variant: value['variant'] is String
                ? LookId(value['variant']! as String)
                : null,
            // A detail's strength is the step's strength (owner, 2026-12-31), not a setting.
            strength: switch (_map(value['settings'])['strength']) {
              final num s when s.isFinite => s.toDouble().clamp(0.0, 1.0),
              _ => null,
            },
          ),
    },
  );
}

Map<String, Object?> _map(Object? raw) =>
    raw is Map<String, Object?> ? raw : const {};

List<String> _words(Object? raw) => [
      for (final w in raw is List ? raw : const [])
        if (w is String) w,
    ];

Map<String, List<String>> _aliases(Object? raw) => {
      for (final MapEntry(:key, :value) in _map(raw).entries)
        key: _words(value),
    };
