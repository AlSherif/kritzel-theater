// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show EffectVocabulary, LookAxis, LookEntry, LookId, LookVocabulary;

import '../domain/look_catalog.dart';
import '../domain/look_definition.dart';
import 'look_providers.dart';

/// The looks the writer may name (plan scene-looks, Decision 8): the theater's definitions
/// behind `stories`' [LookVocabulary] port, so the writer reads them without importing the
/// theater (ADR-0023's pattern). The app shell wires it (`lib/app/stage_wiring.dart`) with
/// [of], so the writer reads the same definitions as the stage (review "Lighting & looks", F5).
///
/// [catalog] gives the definitions.
final class TheaterLookVocabulary implements LookVocabulary {
  const TheaterLookVocabulary(this._catalog);

  /// The vocabulary on [lookCatalogProvider], the theater's one way to its definitions.
  static LookVocabulary of(Ref ref) =>
      TheaterLookVocabulary(() => ref.read(lookCatalogProvider.future));

  final Future<LookCatalog> Function() _catalog;

  @override
  Future<List<LookEntry>> entries(LookAxis axis) async =>
      lookEntries(await _catalog(), axis);

  /// The effect definitions with the times' steady states (plan effects-round-2, T7), as far
  /// as the writer is offered them (plan light-sources-and-shapes: [LookCatalog.writerEffects]).
  @override
  Future<EffectVocabulary> effects() async => (await _catalog()).writerEffects;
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
    // An unoffered time (plan light-rig, Decision 9) plays but isn't offered.
    LookAxis.time => [
        for (final d in catalog.definitions(DefinitionAxis.time))
          if (d.offered) entry(d)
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
