// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/stories/script/script.dart';

import 'screen_lights.dart';
import 'stage_set.dart';
import 'stage_set_flats.dart';
import 'stage_set_library.dart';
import 'stage_set_show.dart';

/// The images a play-through of a stage set stands on: [flats] by screen id, the ways'
/// [tiles] by the id of the screen they lead into, the in-memory [previews] among them, the
/// light sources of each flat image ([lights], by its `DrawingRef`; plan lights-and-toolkit:
/// the light figures play as layers), the drawn clouds of each flat image ([clouds], by its
/// `DrawingRef`; plan drawn-clouds: the cloud figures play as layers), where the picture lies in
/// each flat image with a plate ([pictures], by its `DrawingRef`; plan lighting-part, P2: the
/// stage opening), and whether painting one [failed] (it plays on paper then).
typedef StageSetShowImages = ({
  Map<ScreenId, DrawingRef> flats,
  Map<ScreenId, DrawingRef> tiles,
  Map<String, Uint8List> previews,
  Map<DrawingRef, List<ScreenLight>> lights,
  Map<DrawingRef, List<ScreenCloud>> clouds,
  Map<DrawingRef, PictureArea> pictures,
  bool failed,
});

/// What the theater reads of the family's stage sets (ADR-0023): a narrow read port, like
/// `drawings`' `FigureCatalog` (ADR-0018). The theater plays stage sets; it never changes them.
abstract interface class StageSetCatalog {
  /// All stage sets, as the library lists them.
  Future<List<StageSet>> stageSets();

  /// The stage set [id]; null if it is gone.
  Future<StageSet?> stageSet(StageSetId id);

  /// The bytes of the stored flat image [drawing] names (a show's backdrop); null if it names
  /// none.
  Future<Uint8List?> flatBytes(DrawingRef drawing);

  /// The images of a play-through of [set] with [casting] (see [stageSetShowImages]).
  Future<StageSetShowImages> showImages(StageSet set, StageSetCasting casting,
      {required bool stored});

  /// The light sources of the stored flat image [drawing] names (plan lights-and-toolkit,
  /// Decision 2): its screen's plate lights and light layers as the screen is now; none when it
  /// names no stored screen image.
  Future<List<ScreenLight>> flatLights(DrawingRef drawing);

  /// The drawn clouds of the stored flat image [drawing] names (plan drawn-clouds): its
  /// screen's plate clouds and cloud layers as the screen is now; none when it names no stored
  /// screen image.
  Future<List<ScreenCloud>> flatClouds(DrawingRef drawing);

  /// Where the picture lies in the stored flat image [drawing] names (plan lighting-part, P2):
  /// its screen's plate, or its way's tile plate, as the screen is now; null when it names no
  /// stored flat image or the base is paper.
  Future<PictureArea?> flatPicture(DrawingRef drawing);
}

/// [StageSetCatalog] on the stage set store and its flat images.
final class LibraryStageSetCatalog implements StageSetCatalog {
  const LibraryStageSetCatalog(this._library, this._flats);

  final StageSetLibrary _library;
  final StageSetFlats _flats;

  @override
  Future<List<StageSet>> stageSets() => _library.stageSets();

  @override
  Future<StageSet?> stageSet(StageSetId id) => _library.stageSet(id);

  @override
  Future<Uint8List?> flatBytes(DrawingRef drawing) =>
      _library.flatBytes(FlatId(drawing.id));

  @override
  Future<StageSetShowImages> showImages(StageSet set, StageSetCasting casting,
          {required bool stored}) =>
      stageSetShowImages(_flats, set, casting, stored: stored);

  @override
  Future<List<ScreenLight>> flatLights(DrawingRef drawing) async {
    final screen = await _screenOfFlat(drawing);
    return screen == null ? const [] : _flats.lightsOf(screen);
  }

  @override
  Future<List<ScreenCloud>> flatClouds(DrawingRef drawing) async {
    final screen = await _screenOfFlat(drawing);
    return screen == null ? const [] : _flats.cloudsOf(screen);
  }

  /// The screen whose stored screen image [drawing] names, as it is now; null for none.
  Future<StageScreen?> _screenOfFlat(DrawingRef drawing) async {
    final owner = await _library.flatOwner(FlatId(drawing.id));
    if (owner == null || owner.slot != FlatSlot.screen) return null;
    final set = await _library.stageSet(owner.set);
    return set?.screens.where((s) => s.id == owner.screen).firstOrNull;
  }

  @override
  Future<PictureArea?> flatPicture(DrawingRef drawing) async {
    final owner = await _library.flatOwner(FlatId(drawing.id));
    if (owner == null) return null;
    final set = await _library.stageSet(owner.set);
    final screen = set?.screens.where((s) => s.id == owner.screen).firstOrNull;
    if (screen == null) return null;
    if (owner.slot == FlatSlot.screen) return _flats.pictureOf(screen);
    // A way's tile: only the first loop tile has a flat image (`tileRecipe`).
    if (owner.slot == FlatSlot.tile(0)) return _flats.tilePictureOf(screen);
    return null;
  }
}

/// Paints or looks up the images of a play-through of [set] with [casting]. A [stored] stage
/// set uses its stored flat images where nothing is painted still beyond them; otherwise (an
/// unsaved draft in the editor, or a screen with roles over the cast limit) an image is painted
/// for this show only.
Future<StageSetShowImages> stageSetShowImages(
    StageSetFlats flats, StageSet set, StageSetCasting casting,
    {required bool stored}) async {
  final screenFlats = <ScreenId, DrawingRef>{};
  final tiles = <ScreenId, DrawingRef>{};
  final previews = <String, Uint8List>{};
  final lights = <DrawingRef, List<ScreenLight>>{};
  final clouds = <DrawingRef, List<ScreenCloud>>{};
  final pictures = <DrawingRef, PictureArea>{};
  var failed = false;
  DrawingRef preview(Uint8List bytes) {
    final key = 'preview-${newStageSetId()}';
    previews[key] = bytes;
    return DrawingRef(key);
  }

  for (final screen in set.screens) {
    try {
      final still = casting.stillOn(screen);
      if (stored && still.isEmpty) {
        if (await flats.flatOf(set.id, screen) case final flat?) {
          screenFlats[screen.id] = DrawingRef(flat.value);
        }
      } else {
        screenFlats[screen.id] =
            preview(await flats.previewFlat(screen, still));
      }
      if (screenFlats[screen.id] case final flat?) {
        final shown = await flats.lightsOf(screen);
        if (shown.isNotEmpty) lights[flat] = shown;
        final drawn = await flats.cloudsOf(screen);
        if (drawn.isNotEmpty) clouds[flat] = drawn;
        if (await flats.pictureOf(screen) case final picture?) {
          pictures[flat] = picture;
        }
      }
    } catch (_) {
      // An unreadable file: this screen plays on paper.
      failed = true;
    }
    if (tileRecipe(screen) == null) continue;
    try {
      if (stored) {
        if (await flats.tileFlatOf(set.id, screen) case final flat?) {
          tiles[screen.id] = DrawingRef(flat.value);
        }
      } else if (await flats.previewTile(screen) case final bytes?) {
        tiles[screen.id] = preview(bytes);
      }
      if (tiles[screen.id] case final tile?) {
        if (await flats.tilePictureOf(screen) case final picture?) {
          pictures[tile] = picture;
        }
      }
    } catch (_) {
      failed = true;
    }
  }
  return (
    flats: screenFlats,
    tiles: tiles,
    previews: previews,
    lights: lights,
    clouds: clouds,
    pictures: pictures,
    failed: failed,
  );
}
