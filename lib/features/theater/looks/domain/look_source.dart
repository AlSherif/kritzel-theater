// SPDX-License-Identifier: AGPL-3.0-or-later

import 'effect_definitions.dart';
import 'effect_materials.dart';
import 'look_definition.dart';

/// One definition file as read (plan scene-looks, Decision 2): its [name], the [version] it
/// declares, the definitions that read (broken ones are left out) and what the reader noticed
/// ([notes]: unknown keys, a newer version, skipped definitions; shown in debug builds only)
/// and the effect [categories], [forms] and [materials] it declares (`effects.json`; plans
/// effects-round-2, T7, and effect-forms).
final class LookFile {
  LookFile({
    required this.name,
    required this.version,
    required List<LookDefinition> definitions,
    List<String> notes = const [],
    List<EffectCategoryDefinition> categories = const [],
    Map<String, Map<String, Object?>> sources = const {},
    List<String> indoorWords = const [],
    List<EffectFormDefinition> forms = const [],
    List<EffectMaterialDefinition> materials = const [],
  })  : definitions = List.unmodifiable(definitions),
        notes = List.unmodifiable(notes),
        categories = List.unmodifiable(categories),
        sources = Map.unmodifiable(sources),
        indoorWords = List.unmodifiable(indoorWords),
        forms = List.unmodifiable(forms),
        materials = List.unmodifiable(materials);

  final String name;
  final int version;
  final List<LookDefinition> definitions;
  final List<String> notes;
  final List<EffectCategoryDefinition> categories;

  /// The effect materials' forms and the materials (`forms`, `materials`): the catalog crosses
  /// them into one definition per pair ([crossMaterials]).
  final List<EffectFormDefinition> forms;
  final List<EffectMaterialDefinition> materials;

  /// The light sources it declares by word (`toolkit.json`'s `sources`, plan
  /// light-sources-and-shapes), as read; checked by `lightSourceFrom`.
  final Map<String, Map<String, Object?>> sources;

  /// The setting words that make a scene indoors (`toolkit.json`'s `indoorWords`).
  final List<String> indoorWords;
}

/// Where look definitions come from (port, Decision 3): the bundled files now
/// (`BundledLookSource`); uploaded definitions later (the extensibility spike decides how they
/// arrive and are checked). [LookCatalog] merges the sources in order, the bundled one first.
abstract interface class LookSource {
  /// The files of this source, read; a file that can't be read is left out (with a note in
  /// another file's notes, or none).
  Future<List<LookFile>> files();
}
