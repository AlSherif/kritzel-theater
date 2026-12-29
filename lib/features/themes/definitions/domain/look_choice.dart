// SPDX-License-Identifier: AGPL-3.0-or-later

import 'look_definitions.dart';

/// How the grown-ups' graphite alternates between its two variants (design system section 2):
/// a closed list, because each needs code; a stored name this version doesn't know reads as
/// [random], the default (owner, 2026-12-23: "I prefer random").
enum GraphiteUse { line, shaded, byContent, random }

/// The family's choice of look on this device (ADR-0031): the preset, the graphite setting and
/// the two switches. An unknown [preset] id is kept as it was stored; the catalog shows the
/// default preset for it ([LookCatalog.presetOrDefault]).
final class LookChoice {
  const LookChoice({
    this.preset = PresetId.fallback,
    this.graphite = GraphiteUse.random,
    this.lessMotion = false,
    this.sounds = false,
  });

  /// The defaults: the kids' preset, graphite at random, motion as the device says, sounds off.
  static const defaults = LookChoice();

  final PresetId preset;
  final GraphiteUse graphite;

  /// The app's own "Less motion" switch: on, it turns reduced motion on as well; off, motion
  /// follows the device's setting.
  final bool lessMotion;

  /// The app's "Sounds" switch (design system section 7). Off unless the family switched it
  /// on (owner, 2026-12-29: the generated sounds are placeholders until the audio spike's
  /// recorded ones).
  final bool sounds;

  LookChoice copyWith({
    PresetId? preset,
    GraphiteUse? graphite,
    bool? lessMotion,
    bool? sounds,
  }) =>
      LookChoice(
        preset: preset ?? this.preset,
        graphite: graphite ?? this.graphite,
        lessMotion: lessMotion ?? this.lessMotion,
        sounds: sounds ?? this.sounds,
      );

  @override
  bool operator ==(Object other) =>
      other is LookChoice &&
      other.preset == preset &&
      other.graphite == graphite &&
      other.lessMotion == lessMotion &&
      other.sounds == sounds;

  @override
  int get hashCode => Object.hash(preset, graphite, lessMotion, sounds);

  @override
  String toString() =>
      'LookChoice(${preset.id}, ${graphite.name}, lessMotion: $lessMotion, sounds: $sounds)';
}

/// Where the choice is kept. Reads never fail (anything missing or unreadable is its default);
/// writes throw when the store is unavailable.
abstract interface class LookChoiceStore {
  Future<LookChoice> read();
  Future<void> write(LookChoice choice);
}
