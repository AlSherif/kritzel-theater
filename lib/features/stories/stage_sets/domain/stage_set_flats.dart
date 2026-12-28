// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:typed_data';

import 'package:kritzel_theater/features/stories/script/script.dart';

import 'screen_lights.dart';
import 'stage_set.dart';
import 'stage_set_library.dart';

/// What a flat image shows: a [base] and the [figures] painted on it, back to front.
typedef FlatRecipe = ({ScreenBase base, List<PlacedFigure> figures});

/// Where the picture lies in a flat image, as fractions of its width and height (0..1, from
/// the top-left corner): a plate screen's plate, contained and centred on paper (plan
/// lighting-part, P2). The theater makes it the stage opening.
typedef PictureArea = ({double left, double top, double right, double bottom});

/// Paints a flat image (2048 × 1152 JPEG) from a recipe; implemented in `data/` with the
/// drawings module's flat images (ADR-0015). Figures whose library figure or sprite is gone are
/// skipped; a missing plate paints as paper.
abstract interface class FlatPainter {
  Future<Uint8List> paint(FlatRecipe recipe);

  /// What [paint] would read from the library for [recipe] now (whether each figure and the
  /// plate exist, their orientation, a hash of their images): part of a stored flat image's
  /// key, so a deleted or re-cut figure or a refreshed plate paints a new one.
  Future<String> stamp(FlatRecipe recipe);

  /// Where the picture lies in the flat image painted from [recipe]: its plate's rectangle
  /// (computed from the plate's size, nothing decoded); null for a paper base or a gone plate
  /// (the image is filled to its edges).
  Future<PictureArea?> pictureArea(FlatRecipe recipe);
}

/// The flat recipe of [screen]: its base and its fixed silent figures in list order (the live
/// ones are played as layers of their own), without the figures in [lights] (light sources
/// played as layers so the stage can hide a sun at night; plan lights-and-toolkit, Decision 1)
/// and the figures in [clouds] (drawn clouds played as layers so the stage can darken and move
/// them; plan drawn-clouds). Leaving one out changes the recipe's key, so such a screen's stored
/// flat image is painted once again.
FlatRecipe screenRecipe(StageScreen screen,
        {Set<FigureRef> lights = const {}, Set<FigureRef> clouds = const {}}) =>
    (
      base: screen.base,
      figures: [
        for (final f in screen.figures)
          if (!f.isLive &&
              !lights.contains(f.figure) &&
              !clouds.contains(f.figure))
            f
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
/// unchanged, else one is painted and stored. With a [LightLookup] the screens' light figures
/// and cloud figures stay out of the flat images and are played as layers ([lightsOf]; plan
/// lights-and-toolkit; [cloudsOf]; plan drawn-clouds); without one (tests, older callers) every
/// fixed silent figure is painted in.
final class StageSetFlats {
  StageSetFlats(this._library, this._painter, {LightLookup? lights})
      : _lights = lights;

  final StageSetLibrary _library;
  final FlatPainter _painter;
  final LightLookup? _lights;
  final _pending = <String, Future<FlatId?>>{};

  /// The flat image of [screen] of [set], painted now if there is none for its recipe; null if
  /// the stage set is gone.
  Future<FlatId?> flatOf(StageSetId set, StageScreen screen) async => _flat(
      set,
      screen.id,
      FlatSlot.screen,
      screenRecipe(screen,
          lights: await _lightFigures(screen),
          clouds: await _cloudFigures(screen)));

  /// The light sources [screen] shows (its plate's, its light layers); none without a
  /// [LightLookup].
  Future<List<ScreenLight>> lightsOf(StageScreen screen) async =>
      switch (_lights) {
        final lookup? => screenLights(screen, lookup),
        null => const [],
      };

  Future<Set<FigureRef>> _lightFigures(StageScreen screen) async =>
      switch (_lights) {
        final lookup? => lightFigures(screen, lookup),
        null => const {},
      };

  /// The drawn clouds [screen] shows (its plate's, its cloud layers; plan drawn-clouds); none
  /// without a [LightLookup].
  Future<List<ScreenCloud>> cloudsOf(StageScreen screen) async =>
      switch (_lights) {
        final lookup? => screenClouds(screen, lookup),
        null => const [],
      };

  Future<Set<FigureRef>> _cloudFigures(StageScreen screen) async =>
      switch (_lights) {
        final lookup? => cloudFigures(screen, lookup),
        null => const {},
      };

  /// The flat image of the repeating tile of the way into [screen] of [set] (slot `tile-0`: a
  /// plate shown contained and centred on paper, no figures), painted now if there is none for
  /// its recipe; null if the way has no plate tile or the stage set is gone. A paper tile needs
  /// no image (the script's canvas fill).
  Future<FlatId?> tileFlatOf(StageSetId set, StageScreen screen) async {
    final recipe = tileRecipe(screen);
    if (recipe == null) return null;
    return _flat(set, screen.id, FlatSlot.tile(0), recipe);
  }

  /// Where the picture lies in [screen]'s flat image (its plate's rectangle); null for a paper
  /// screen or a gone plate. Figures don't move it, so it holds for a preview too.
  Future<PictureArea?> pictureOf(StageScreen screen) =>
      _painter.pictureArea((base: screen.base, figures: const []));

  /// Where the picture lies in the flat image of the repeating tile of the way into [screen];
  /// null without a plate tile or for a gone plate.
  Future<PictureArea?> tilePictureOf(StageScreen screen) async {
    final recipe = tileRecipe(screen);
    return recipe == null ? null : _painter.pictureArea(recipe);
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
  /// cast), in screen order, without its light and cloud figures (they play as layers); not
  /// stored.
  Future<Uint8List> previewFlat(
      StageScreen screen, Iterable<PlacedFigure> alsoFlatten) async {
    final extra = {for (final f in alsoFlatten) f.id};
    final layers = {
      ...await _lightFigures(screen),
      ...await _cloudFigures(screen),
    };
    return _painter.paint((
      base: screen.base,
      figures: [
        for (final f in screen.figures)
          if ((!f.isLive && !layers.contains(f.figure)) || extra.contains(f.id))
            f
      ],
    ));
  }
}
