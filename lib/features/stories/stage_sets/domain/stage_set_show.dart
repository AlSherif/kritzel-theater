// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/script/script.dart';

import 'stage_set.dart';

/// Who plays in a show of a stage set (ADR-0015): its live placed figures as roles, split
/// into the [cast] and the [overflow] that is painted still.
///
/// A role is one library figure over all screens: the k-th live placement of a figure on a
/// screen plays the figure's k-th role, so the same figure placed on two screens is one cast
/// member that glides across a pan (and two of it on one screen are two members). A fixed
/// silent placement is never a role: it is painted into its screen's flat image, even where the
/// same figure is live elsewhere.
final class StageSetCasting {
  StageSetCasting._(this.cast, this.overflow, this._roles);

  /// The cast members, each as its first placement: actors first, then fixed figures that make
  /// sounds, then movable ones, each group by first appearance (screen, then screen order).
  final List<PlacedFigure> cast;

  /// The roles past the cast limit, as their first placements, in the same order.
  final List<PlacedFigure> overflow;

  /// Index in `[...cast, ...overflow]` of each live placement, by screen and placement id.
  final Map<(ScreenId, PlacedFigureId), int> _roles;

  /// All roles (cast and overflow): the distinct live figures over all screens.
  int get roles => cast.length + overflow.length;

  /// The cast index of [figure] placed on [screen]; null if it is not cast (fixed and silent,
  /// gone from the library or over the limit).
  int? castIndex(StageScreen screen, PlacedFigure figure) {
    final index = _roles[(screen.id, figure.id)];
    return index != null && index < cast.length ? index : null;
  }

  /// The live placements on [screen] whose role is over the limit, in screen order: painted
  /// still into the screen's preview flat.
  List<PlacedFigure> stillOn(StageScreen screen) => [
        for (final f in screen.figures)
          if (_roles[(screen.id, f.id)] case final i? when i >= cast.length) f,
      ];
}

/// The roles of [set] (see [StageSetCasting]) from its live placements whose library figure is
/// [available], split at the cast limit: at most [ScriptLimits.maxCharacters] - [extras] are cast
/// (six since ADR-0022), the rest overflow.
StageSetCasting stageSetCasting(StageSet set,
    {int extras = 0, bool Function(FigureRef figure)? available}) {
  // Roles by key (figure, occurrence on a screen), in order of first appearance.
  final firstOf = <(FigureRef, int), PlacedFigure>{};
  final keyOf = <(ScreenId, PlacedFigureId), (FigureRef, int)>{};
  for (final screen in set.screens) {
    final seen = <FigureRef, int>{};
    for (final f in screen.figures) {
      if (!f.isLive || !(available?.call(f.figure) ?? true)) continue;
      final occurrence = seen[f.figure] ?? 0;
      seen[f.figure] = occurrence + 1;
      final key = (f.figure, occurrence);
      firstOf.putIfAbsent(key, () => f);
      keyOf[(screen.id, f.id)] = key;
    }
  }
  final keys = firstOf.keys.toList();
  final ordered = [
    for (final role in [StageRole.actor, StageRole.fixed, StageRole.movable])
      for (final key in keys)
        if (firstOf[key]!.role == role) key,
  ];
  final index = {for (final (i, key) in ordered.indexed) key: i};
  final room = (ScriptLimits.maxCharacters - extras)
      .clamp(0, ScriptLimits.maxCharacters);
  final firsts = [for (final key in ordered) firstOf[key]!];
  return StageSetCasting._(
    firsts.take(room).toList(),
    firsts.skip(room).toList(),
    {for (final MapEntry(:key, :value) in keyOf.entries) key: index[value]!},
  );
}

/// A figure in a show of the theater ("try on stage", a stage set's play-through): a library
/// figure that enters, or a stage set's figure in place. Its rules belong to the stage sets (the
/// editor and the theater both use it, ADR-0023).
final class ShowFigure {
  const ShowFigure({
    required this.figure,
    this.name,
    this.speaks = false,
    this.acts = true,
    this.moves = true,
    this.at,
    this.scale = 1.0,
    this.facing = Facing.right,
  });

  final FigureRef figure;

  /// The family's name for it; null = unnamed.
  final String? name;

  /// Says hello (it makes sounds); otherwise it wiggles.
  final bool speaks;

  /// Takes part: says hello or wiggles; otherwise it only stands (no show sets this since the
  /// original setup went, plan default-roles).
  final bool acts;

  /// Exits at the end; a fixed figure of a stage set never moves (it only speaks, ADR-0015).
  final bool moves;

  /// In place from the start (a stage set's live figure); null = it enters.
  final StagePoint? at;

  /// Size of a figure in place, relative to the base figure height: its placement's scale
  /// (clamped to the script's scale range).
  final double scale;

  /// The side it looks to on the stage (the script's `Facing`); the theater turns the sprite by
  /// how it is drawn (ADR-0012).
  final Facing facing;
}
