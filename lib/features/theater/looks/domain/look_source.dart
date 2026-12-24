// SPDX-License-Identifier: AGPL-3.0-or-later

import 'effect_definitions.dart';
import 'look_definition.dart';

/// One definition file as read (plan scene-looks, Decision 2): its [name], the [version] it
/// declares, the definitions that read (broken ones are left out) and what the reader noticed
/// ([notes]: unknown keys, a newer version, skipped definitions; shown in debug builds only)
/// and the effect [categories] it declares (`effects.json`; plan effects-round-2, T7).
final class LookFile {
  LookFile({
    required this.name,
    required this.version,
    required List<LookDefinition> definitions,
    List<String> notes = const [],
    List<EffectCategoryDefinition> categories = const [],
  })  : definitions = List.unmodifiable(definitions),
        notes = List.unmodifiable(notes),
        categories = List.unmodifiable(categories);

  final String name;
  final int version;
  final List<LookDefinition> definitions;
  final List<String> notes;
  final List<EffectCategoryDefinition> categories;
}

/// Where look definitions come from (port, Decision 3): the bundled files now
/// (`BundledLookSource`); uploaded definitions later (the extensibility spike decides how they
/// arrive and are checked). [LookCatalog] merges the sources in order, the bundled one first.
abstract interface class LookSource {
  /// The files of this source, read; a file that can't be read is left out (with a note in
  /// another file's notes, or none).
  Future<List<LookFile>> files();
}
