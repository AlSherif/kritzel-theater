// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories_model.dart'
    show EffectId, EffectVocabulary;

import '../../effects/effects_model.dart';
import 'effect_definitions.dart';
import 'effect_materials.dart';
import 'look_definition.dart';
import 'look_source.dart';
import 'look_values.dart' as v;
import 'look_values.dart' show StyleValues, TimeValues, WeatherValues;

/// Every look definition the theater knows, by axis and id (plan scene-looks, Decisions 2–3),
/// with the fallbacks of ADR-0028: an unknown id of an axis plays its neutral entry
/// ([neutralIds]), an unknown variant its renderer's default.
///
/// Built from the files of its sources in order ([LookCatalog.merge]): the first source (the
/// bundled files) is authoritative; a later source may add ids, never replace one (its
/// definition is left out with a note).
final class LookCatalog {
  LookCatalog._(this._byAxis, List<String> notes,
      List<EffectCategoryDefinition> categories,
      {Map<String, LightSourceLook> sources = const {},
      Set<String> indoorWords = const {},
      List<EffectFormDefinition> forms = const [],
      List<EffectMaterialDefinition> materials = const []})
      : effectForms = List.unmodifiable(forms),
        effectMaterials = List.unmodifiable(materials),
        notes = List.unmodifiable(notes),
        effectCategories = List.unmodifiable(categories),
        lightSources = Map.unmodifiable({...builtInLightSources, ...sources}),
        indoorWords = Set.unmodifiable(
            indoorWords.isEmpty ? builtInIndoorWords : indoorWords);

  /// A catalog without definitions: every axis plays its built-in neutral look.
  factory LookCatalog.empty() => LookCatalog.merge(const []);

  /// The catalog of [sources]' files, in order (each source's files in their order).
  factory LookCatalog.merge(List<List<LookFile>> sources) {
    final byAxis = {
      for (final a in DefinitionAxis.values) a: <String, LookDefinition>{}
    };
    final notes = <String>[];
    final categories = <String, EffectCategoryDefinition>{};
    final lightSources = <String, LightSourceLook>{};
    final indoorWords = <String>{};
    final forms = <String, EffectFormDefinition>{};
    final materials = <String, EffectMaterialDefinition>{};
    for (final (index, files) in sources.indexed) {
      for (final file in files) {
        notes.addAll(file.notes);
        for (final MapEntry(:key, :value) in file.sources.entries) {
          // The first source's (the bundled files') entry wins, as for definitions.
          if (lightSources.containsKey(key)) continue;
          try {
            lightSources[key] = v.lightSourceFrom(value);
          } on FormatException catch (e) {
            notes.add('${file.name}: source $key is broken, skipped ($e)');
          }
        }
        indoorWords.addAll(file.indoorWords);
        for (final f in file.forms) {
          forms.putIfAbsent(f.id, () => f);
        }
        for (final m in file.materials) {
          materials.putIfAbsent(m.id, () => m);
        }
        for (final c in file.categories) {
          if (categories.containsKey(c.id)) {
            notes.add('${file.name}: category ${c.id} is known, not replaced');
          } else {
            categories[c.id] = c;
          }
        }
        for (final d in file.definitions) {
          final known = byAxis[d.axis]!;
          if (known.containsKey(d.id)) {
            notes.add(index == 0
                ? '${file.name}: ${d.id} defined twice, the first one kept'
                : '${file.name}: ${d.id} is built in, not replaced');
            continue;
          }
          known[d.id] = d;
        }
      }
    }
    // Every material in every form (plan effect-forms): plain definitions from here on.
    byAxis[DefinitionAxis.effect] = crossMaterials([
      ...forms.values
    ], [
      ...materials.values
    ], byAxis[DefinitionAxis.effect]!, notes: notes);
    // An effect whose parent isn't defined, or whose category isn't declared, is a note.
    final effects = byAxis[DefinitionAxis.effect]!;
    for (final id in effects.keys) {
      final parent = EffectId(id).parent;
      if (!categories.containsKey(EffectId(id).category)) {
        notes.add('effect $id: its category is not declared');
      } else if (parent != null && !effects.containsKey(parent.id)) {
        notes.add('effect $id: its parent ${parent.id} is not defined');
      }
    }
    return LookCatalog._(byAxis, notes, [...categories.values],
        sources: lightSources,
        indoorWords: indoorWords,
        forms: [...forms.values],
        materials: [...materials.values]);
  }

  final Map<DefinitionAxis, Map<String, LookDefinition>> _byAxis;

  /// What the readers noticed: unknown keys, newer files, skipped or duplicate definitions.
  final List<String> notes;

  /// The effect categories, in file order (plan effects-round-2, T7).
  final List<EffectCategoryDefinition> effectCategories;

  /// The effect materials' forms and the materials, in file order (plan effect-forms): what a
  /// menu names instead of the sixty ids they cross to.
  final List<EffectFormDefinition> effectForms;
  final List<EffectMaterialDefinition> effectMaterials;

  /// The light sources by word (plan light-sources-and-shapes): the bundled `sources` over the
  /// built-in table ([builtInLightSources]).
  final Map<String, LightSourceLook> lightSources;

  /// The setting words that make a scene indoors ([builtInIndoorWords] when no file has any).
  final Set<String> indoorWords;

  /// The light source [word] (a light word or a light effect's preset; [lightSourceOf]).
  LightSourceLook lightSource(String? word) =>
      lightSourceOf(word, lightSources);

  /// The effects as the stage's vocabulary: the categories, every effect definition and the
  /// steady states every time's tags name (ADR-0030; isaqb H1), offered or not: a story may
  /// name what the writer isn't offered yet (plan light-sources-and-shapes).
  late final EffectVocabulary effects = effectVocabularyFrom(effectCategories,
      definitions(DefinitionAxis.effect), definitions(DefinitionAxis.time));

  /// The effects the writer is offered (its menu and its mapper; plan light-sources-and-shapes):
  /// without the definitions, settings and setting values marked `offered: false` (`effects.json`)
  /// and without the unoffered times' steady states and the categories nothing is offered of.
  late final EffectVocabulary writerEffects = effectVocabularyFrom(
      [
        // A category none of whose effects is offered yet stays out, too (plan effect-looks).
        for (final c in effectCategories)
          if (c.states ||
              definitions(DefinitionAxis.effect)
                  .any((d) => d.offered && EffectId(d.id).category == c.id))
            c
      ],
      [
        for (final d in definitions(DefinitionAxis.effect))
          if (d.offered) d
      ],
      [
        for (final t in definitions(DefinitionAxis.time))
          if (t.offered) t
      ],
      offeredOnly: true,
      unoffered: [
        for (final d in definitions(DefinitionAxis.effect))
          if (!d.offered) d
      ]);

  /// The renderer parts the effect [id] plays (its own or its nearest ancestor's).
  List<Map<String, Object?>> effectPartsOf(EffectId id) =>
      effectParts(id, (i) => find(DefinitionAxis.effect, i));

  /// The tint rules (the light category's `tints`); empty without one.
  List<Map<String, Object?>> get tintRules =>
      effectCategories.where((c) => c.id == 'light').firstOrNull?.tints ??
      const [];

  /// Whether the catalog has no definition at all ([LookCatalog.empty], or files without any).
  bool get isEmpty => _byAxis.values.every((byId) => byId.isEmpty);

  /// The ids of [axis], in file order.
  List<String> ids(DefinitionAxis axis) => [..._byAxis[axis]!.keys];

  /// The definitions of [axis], in file order.
  List<LookDefinition> definitions(DefinitionAxis axis) =>
      [..._byAxis[axis]!.values];

  /// Every definition of every axis.
  Iterable<LookDefinition> get all => _byAxis.values.expand((m) => m.values);

  /// The definition of [id] on [axis], if there is one.
  LookDefinition? find(DefinitionAxis axis, String id) => _byAxis[axis]![id];

  /// The definition of [id] on [axis], else the axis's neutral entry (null when that is missing
  /// too: the built-in neutral values play).
  LookDefinition? resolve(DefinitionAxis axis, String id) =>
      find(axis, id) ??
      switch (neutralIds[axis]) {
        final neutral? => find(axis, neutral),
        null => null,
      };

  /// The variant ids of [renderer], in file order.
  List<String> variantIds(String renderer) => [
        for (final d in _byAxis[DefinitionAxis.variant]!.values)
          if (d.renderer == renderer) d.id
      ];

  /// The default variant of [renderer] (the one marked `default`, else the first; a made-up
  /// `<renderer>.none` when it has none).
  String defaultVariant(String renderer) {
    final list = [
      for (final d in _byAxis[DefinitionAxis.variant]!.values)
        if (d.renderer == renderer) d
    ];
    return (list.where((d) => d.isDefault).firstOrNull ?? list.firstOrNull)
            ?.id ??
        '$renderer.none';
  }

  /// The variant id of [renderer] that plays for [id] under [limits] (plan audience-setting):
  /// for the little ones a variant marked `scary` plays its `gentle` counterpart when that is a
  /// variant of the same renderer; otherwise [id] as it is (an unknown id stays, the renderer's
  /// default plays it).
  String forAudience(String renderer, String id, AudienceLimits limits) {
    if (!limits.gentleVariants) return id;
    final d = variant(renderer, id);
    final gentle = d != null && d.scary ? d.gentle : null;
    if (gentle == null) return id;
    final g = find(DefinitionAxis.variant, gentle);
    return g != null && g.renderer == renderer ? g.id : id;
  }

  /// The variant of [renderer] named [id], else the renderer's default.
  LookDefinition? variant(String renderer, String? id) {
    final d = id == null ? null : find(DefinitionAxis.variant, id);
    if (d != null && d.renderer == renderer) return d;
    return find(DefinitionAxis.variant, defaultVariant(renderer));
  }

  /// The time [id] plays as under [limits] (plan light-sources-and-shapes, Decision 6): for
  /// the little ones a time marked `scary` plays its `gentle` counterpart (pitch black: a strong
  /// night), with the strength it names (`gentleStrength`; null: the scene's); otherwise [id].
  ({String id, String? strength}) timeForAudience(
      String id, AudienceLimits limits) {
    final d = find(DefinitionAxis.time, id);
    if (!limits.gentleVariants || d == null || !d.scary) {
      return (id: id, strength: null);
    }
    final gentle = d.gentle;
    if (gentle == null || find(DefinitionAxis.time, gentle) == null) {
      return (id: id, strength: null);
    }
    final strength = d.json['gentleStrength'];
    return (id: gentle, strength: strength is String ? strength : null);
  }

  /// The time of day [id] (an unknown one: the neutral time, `noon`; an alias plays its time,
  /// plan light-rig).
  TimeValues time(String id) => v.timeValues(resolve(DefinitionAxis.time, id),
      find: (other) => find(DefinitionAxis.time, other));

  /// The times of the day in their order (plan light-rig, "The moving sun"): each time with an
  /// `order` that is no alias, the first of each order (`night` before `moonlitNight`), sorted
  /// by it; what a change of time travels through.
  late final List<({String id, double order})> timesOfDay = () {
    final seen = <double>{};
    final list = <({String id, double order})>[];
    for (final d in definitions(DefinitionAxis.time)) {
      if (d.json['aliasOf'] != null) continue;
      final order = time(d.id).look.order;
      if (order == null || !seen.add(order)) continue;
      list.add((id: d.id, order: order));
    }
    return list..sort((a, b) => a.order.compareTo(b.order));
  }();

  /// The season [id] (an unknown one: none).
  StyleValues season(String id) =>
      v.styleValues(resolve(DefinitionAxis.season, id));

  /// The mood look [id] (an unknown one: none).
  StyleValues mood(String id) =>
      v.styleValues(resolve(DefinitionAxis.mood, id));

  /// The weather [id] at day or [night] (an unknown one: the neutral weather).
  WeatherValues weather(String id, {required bool night}) =>
      v.weatherValues(resolve(DefinitionAxis.weather, id), night: night);

  /// The lightning, clouds, stream and rainbow of a variant (null: the renderer's default).
  LightningLook lightningOf(LookDefinition? d) => v.lightningOf(d);
  CloudLook cloudsOf(LookDefinition? d) => v.cloudsOf(d);
  StreamLook streamOf(LookDefinition? d) => v.streamOf(d);
  BowLook rainbowOf(LookDefinition? d) => v.rainbowOf(d);
  MagicGlowLook glowOf(LookDefinition? d) => v.glowOf(d);

  /// The colour wash preset [id]; null when it is unknown or no wash.
  ColourWashSpec? wash(String id) {
    final j = find(DefinitionAxis.toolkit, id)?.json['wash'];
    return j is Map<String, Object?> ? v.washFrom(j) : null;
  }

  /// The particle preset [id]; null when it is unknown or no particles.
  ParticleSpec? particles(String id) {
    final j = find(DefinitionAxis.toolkit, id)?.json['particles'];
    return j is Map<String, Object?> ? v.particlesFrom(j) : null;
  }
}
