// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/stories/script/script.dart';

import 'stage_set.dart';
import 'stage_set_flats.dart';
import 'stage_set_library.dart';
import 'stage_set_show.dart';

/// The images a play-through of a stage set stands on: [flats] by screen id, the ways'
/// [tiles] by the id of the screen they lead into, the in-memory [previews] among them, and
/// whether painting one [failed] (it plays on paper then).
typedef StageSetShowImages = ({
  Map<ScreenId, DrawingRef> flats,
  Map<ScreenId, DrawingRef> tiles,
  Map<String, Uint8List> previews,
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
    } catch (_) {
      failed = true;
    }
  }
  return (
    flats: screenFlats,
    tiles: tiles,
    previews: previews,
    failed: failed,
  );
}
