// SPDX-License-Identifier: AGPL-3.0-or-later

import 'effect_vocabulary.dart';
import 'look_id.dart';

/// The axes of the theater's look definitions the writer can choose from (ADR-0028).
enum LookAxis { weather, season, time, mood, variant, wash, particles }

/// One look the writer may name: its [id] on its [axis], what the family sees ([labels] by
/// language, `de` and `en`), one English sentence for the writer's instructions ([writerHint]),
/// and for a variant the stage effect kind it belongs to ([effectKind], e.g. `thunder`).
final class LookEntry {
  LookEntry(this.id, this.axis, Map<String, String> labels, this.writerHint,
      {this.effectKind})
      : labels = Map.unmodifiable(labels);

  final LookId id;
  final LookAxis axis;
  final Map<String, String> labels;
  final String writerHint;
  final String? effectKind;
}

/// The looks the theater can play, by axis (port, ADR-0028): `stories` (the writer, plan
/// writer-looks) reads it; the theater implements it from its definitions and the app shell wires
/// it (plan scene-looks), as `StoryStage` (ADR-0023). The definitions stay the theater's single
/// source; the script checks ids only by their form.
abstract interface class LookVocabulary {
  /// The looks of [axis], in the definitions' order.
  Future<List<LookEntry>> entries(LookAxis axis);

  /// The effects the theater can play (ADR-0030): their categories and definitions, the steady
  /// states built from the times; the writer's mapper reads effect texts with them.
  Future<EffectVocabulary> effects();
}
