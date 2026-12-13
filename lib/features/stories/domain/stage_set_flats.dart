// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:typed_data';

import 'package:kritzel_theater/features/story_script/story_script.dart';

import 'stage_set.dart';
import 'stage_set_library.dart';

/// What a flat image shows: a [base] and the [figures] painted on it, back to front.
typedef FlatRecipe = ({ScreenBase base, List<PlacedFigure> figures});

/// Paints a flat image (2048 × 1152 JPEG) from a recipe; implemented in `data/` with the
/// drawings module's flat images (ADR-0015). Figures whose library figure or sprite is gone are
/// skipped; a missing plate paints as paper.
abstract interface class FlatPainter {
  Future<Uint8List> paint(FlatRecipe recipe);

  /// What [paint] would read from the library for [recipe] now (whether each figure and the
  /// plate exist, their orientation, a hash of their images): part of a stored flat image's
  /// key, so a deleted or re-cut figure or a refreshed plate paints a new one.
  Future<String> stamp(FlatRecipe recipe);
}

/// The flat recipe of [screen]: its base and its fixed silent figures in list order (the live
/// ones are played as layers of their own).
FlatRecipe screenRecipe(StageScreen screen) => (
      base: screen.base,
      figures: [
        for (final f in screen.figures)
          if (!f.isLive) f
      ],
    );

/// The flat recipe of the repeating tile of the way into [screen]: the tile's plate without
/// figures; null if the way has no tile or a paper tile (played as the script's canvas fill).
FlatRecipe? tileRecipe(StageScreen screen) => switch (screen.way?.loop) {
      [final PlateScreenBase tile, ...] => (base: tile, figures: const []),
      _ => null,
    };

/// [recipe] with the library's [stamp] of it as canonical JSON (sorted keys): the key of a
/// stored flat image. Holds only what is painted, so names, roles of live figures, tags and the
/// setting can change without a new flat image.
String recipeJson(FlatRecipe recipe, {String stamp = ''}) => _canonical({
      'stamp': stamp,
      'base': _base(recipe.base),
      'figures': [
        for (final f in recipe.figures)
          {
            'figure': f.figure.id,
            'x': f.x,
            'y': f.y,
            'scale': f.scale,
            'facing': f.facing.name,
          },
      ],
    });

Object? _base(ScreenBase base) => switch (base) {
      PaperScreenBase(fill: SolidFill(:final argb)) => {
          'type': 'paper',
          'fill': {'type': 'solid', 'argb': argb},
        },
      PaperScreenBase(fill: GradientFill(:final topArgb, :final bottomArgb)) =>
        {
          'type': 'paper',
          'fill': {
            'type': 'gradient',
            'topArgb': topArgb,
            'bottomArgb': bottomArgb,
          },
        },
      PlateScreenBase(:final plate) => {'type': 'plate', 'figure': plate.id},
    };

String _canonical(Object? value) => jsonEncode(_sorted(value));

Object? _sorted(Object? value) => switch (value) {
      Map<String, Object?>() => {
          for (final key in value.keys.toList()..sort())
            key: _sorted(value[key]),
        },
      List<Object?>() => [for (final v in value) _sorted(v)],
      _ => value,
    };

/// The flat images of stage sets' screens (ADR-0015): a stored one is used while its recipe is
/// unchanged, else one is painted and stored.
final class StageSetFlats {
  StageSetFlats(this._library, this._painter);

  final StageSetLibrary _library;
  final FlatPainter _painter;
  final _pending = <String, Future<FlatId?>>{};

  /// The flat image of [screen] of [set], painted now if there is none for its recipe; null if
  /// the stage set is gone.
  Future<FlatId?> flatOf(StageSetId set, StageScreen screen) =>
      _flat(set, screen.id, FlatSlot.screen, screenRecipe(screen));

  /// The flat image of the repeating tile of the way into [screen] of [set] (slot `tile-0`: a
  /// plate shown contained and centred on paper, no figures), painted now if there is none for
  /// its recipe; null if the way has no plate tile or the stage set is gone. A paper tile needs
  /// no image (the script's canvas fill).
  Future<FlatId?> tileFlatOf(StageSetId set, StageScreen screen) async {
    final recipe = tileRecipe(screen);
    if (recipe == null) return null;
    return _flat(set, screen.id, FlatSlot.tile(0), recipe);
  }

  Future<FlatId?> _flat(
      StageSetId set, ScreenId screen, FlatSlot slot, FlatRecipe recipe) async {
    final json = recipeJson(recipe, stamp: await _painter.stamp(recipe));
    final key = '${set.value}/${screen.value}/${slot.value}/$json';
    // Concurrent requests for one slot and recipe share one run (a block body, see
    // ActorFreeBackdrops.forDrawing in drawings).
    return _pending[key] ??=
        _make(set, screen, slot, recipe, json).whenComplete(() {
      _pending.remove(key);
    });
  }

  Future<FlatId?> _make(StageSetId set, ScreenId screen, FlatSlot slot,
      FlatRecipe recipe, String json) async {
    final stored = await _library.flatId(set, screen, slot, json);
    if (stored != null) return stored;
    final jpeg = await _painter.paint(recipe);
    return _library.storeFlat(set, screen, slot, json, jpeg);
  }

  /// A flat image of the repeating tile of the way into [screen], not stored (an unsaved
  /// draft); null if the way has no plate tile.
  Future<Uint8List?> previewTile(StageScreen screen) async {
    final recipe = tileRecipe(screen);
    return recipe == null ? null : _painter.paint(recipe);
  }

  /// A flat image of [screen] with [alsoFlatten] painted in too (live figures the show can't
  /// cast), in screen order; not stored.
  Future<Uint8List> previewFlat(
      StageScreen screen, Iterable<PlacedFigure> alsoFlatten) {
    final extra = {for (final f in alsoFlatten) f.id};
    return _painter.paint((
      base: screen.base,
      figures: [
        for (final f in screen.figures)
          if (!f.isLive || extra.contains(f.id)) f
      ],
    ));
  }
}
