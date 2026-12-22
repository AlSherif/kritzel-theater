// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories.dart'
    show LookAxis, LookEntry, LookId, LookVocabulary;

import '../data/bundled_look_source.dart';
import '../domain/look_catalog.dart';
import '../domain/look_definition.dart';

/// The looks the writer may name (plan scene-looks, Decision 8): the theater's definitions
/// behind `stories`' [LookVocabulary] port, so the writer reads them without importing the
/// theater (ADR-0023's pattern). The app shell wires it (`lib/app/stage_wiring.dart`).
///
/// [catalog] gives the definitions (default: the bundled files, read once and kept).
final class TheaterLookVocabulary implements LookVocabulary {
  const TheaterLookVocabulary([this._catalog]);

  final Future<LookCatalog> Function()? _catalog;

  static Future<LookCatalog>? _bundled;

  @override
  Future<List<LookEntry>> entries(LookAxis axis) async {
    final catalog = await (_catalog?.call() ??
        (_bundled ??= loadLookCatalog([BundledLookSource()])));
    return lookEntries(catalog, axis);
  }
}

/// The entries of [axis] in [catalog], in the definitions' order: the toolkit's presets split
/// into colour washes and particles; a variant names the stage effect kind it belongs to.
List<LookEntry> lookEntries(LookCatalog catalog, LookAxis axis) {
  LookEntry entry(LookDefinition d, {String? effectKind}) =>
      LookEntry(LookId(d.id), axis, d.labels, d.writerHint,
          effectKind: effectKind);
  return switch (axis) {
    LookAxis.weather => [
        for (final d in catalog.definitions(DefinitionAxis.weather)) entry(d)
      ],
    LookAxis.season => [
        for (final d in catalog.definitions(DefinitionAxis.season)) entry(d)
      ],
    LookAxis.time => [
        for (final d in catalog.definitions(DefinitionAxis.time)) entry(d)
      ],
    LookAxis.mood => [
        for (final d in catalog.definitions(DefinitionAxis.mood)) entry(d)
      ],
    LookAxis.variant => [
        for (final d in catalog.definitions(DefinitionAxis.variant))
          entry(d, effectKind: effectKindOf(d.renderer)),
      ],
    LookAxis.wash => [
        for (final d in catalog.definitions(DefinitionAxis.toolkit))
          if (d.json['wash'] != null) entry(d)
      ],
    LookAxis.particles => [
        for (final d in catalog.definitions(DefinitionAxis.toolkit))
          if (d.json['particles'] != null) entry(d)
      ],
  };
}

/// The stage effect kind (`stories`' `StageEffectKind` name) a variant's [renderer] belongs to:
/// the lightning to `thunder`, the others by their own name (`clouds`, `rain`, `snow`,
/// `rainbow`); the sky bodies' and the magic glow's renderers have no stage effect step and
/// keep their renderer's name (`stars`, `sun`, `moon`, `glow`).
String? effectKindOf(String? renderer) =>
    renderer == 'lightning' ? 'thunder' : renderer;
