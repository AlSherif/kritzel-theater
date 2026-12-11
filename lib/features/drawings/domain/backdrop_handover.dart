// SPDX-License-Identifier: AGPL-3.0-or-later

import 'figure_orientation.dart';
import 'ids.dart';
import 'scenery_layout.dart';

/// The role a legacy backdrop's figure starts with in its stage set (ADR-0015): the figure's
/// suggested role (plan default-roles renames the source to the figure's default role).
enum StartingRole { actor, prop, scenery }

/// A figure of a legacy backdrop, placed like a layout item: [x] its centre, [y] its foot line
/// (0..1 of the stage), [scale] relative to the base figure height, looking to [facing]. [id] is
/// the backdrop item's id (null for a kept figure of a drawing base). [name], [role] and
/// [speaks] are read from the library figure.
typedef LegacyFigure = ({
  BackdropItemId? id,
  FigureId figure,
  double x,
  double y,
  double scale,
  StageFacing facing,
  String? name,
  StartingRole role,
  bool speaks,
});

/// What a legacy backdrop was painted on.
sealed class LegacyBase {
  const LegacyBase();
}

/// A paper canvas with a [fill].
final class LegacyPaper extends LegacyBase {
  const LegacyPaper(this.fill);

  final LayoutFill fill;
}

/// A scanned [drawing]; its figures the family kept are in [kept], each at its original place
/// (the geometry of `originalSetup`), back to front in the order they were saved.
final class LegacyDrawing extends LegacyBase {
  LegacyDrawing(this.drawing, List<LegacyFigure> kept)
      : kept = List.unmodifiable(kept);

  final DrawingId drawing;
  final List<LegacyFigure> kept;
}

/// An M2.5 saved backdrop waiting to be handed over to `stories` as a stage set.
final class LegacyBackdrop {
  LegacyBackdrop({
    required this.id,
    required this.name,
    required List<String> tags,
    required this.createdAt,
    required this.updatedAt,
    required this.base,
    required List<LegacyFigure> items,
  })  : tags = List.unmodifiable(tags),
        items = List.unmodifiable(items);

  final BackdropId id;
  final String? name;
  final List<String> tags;
  final DateTime createdAt;
  final DateTime updatedAt;
  final LegacyBase base;

  /// The placed figures whose library figure still exists, back to front.
  final List<LegacyFigure> items;
}

/// Hands the M2.5 saved backdrops over to `stories` (ADR-0015): the legacy tables stay declared
/// until before the beta and are emptied backdrop by backdrop.
abstract interface class BackdropHandover {
  /// The saved backdrops not yet handed over, oldest first.
  Future<List<LegacyBackdrop>> pending();

  /// Deletes the saved backdrop [id], its tags and its flat image. Unknown ids are ignored.
  Future<void> finish(BackdropId id);
}
