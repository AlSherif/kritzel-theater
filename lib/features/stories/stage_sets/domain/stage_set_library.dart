// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/resources/resources.dart';

import 'stage_set.dart';
import 'stage_set_analysis.dart';

/// Id of a stored flat image of a screen (a JPEG in the stories folder). The theater reaches it
/// as a `DrawingRef` with the same string.
extension type const FlatId(String value) {}

/// Which flat image of a screen: the screen itself or one of its way's loop tiles.
extension type const FlatSlot._(String value) {
  static const screen = FlatSlot._('screen');

  /// The flat image of the loop tile [index] (0..[StageSetLimits.maxFormatLoopTiles] - 1).
  factory FlatSlot.tile(int index) {
    if (index < 0 || index >= StageSetLimits.maxFormatLoopTiles) {
      throw ArgumentError('A loop tile index is 0..'
          '${StageSetLimits.maxFormatLoopTiles - 1}: $index');
    }
    return FlatSlot._('tile-$index');
  }

  /// The slot named [value]; throws an [ArgumentError] for an unknown name.
  factory FlatSlot.parse(String value) {
    if (value == screen.value) return screen;
    for (var i = 0; i < StageSetLimits.maxFormatLoopTiles; i++) {
      if (value == 'tile-$i') return FlatSlot._(value);
    }
    throw ArgumentError('Unknown flat slot: $value');
  }
}

/// The family's stage sets, kept on the device (ADR-0015). Implemented in `data/` (drift
/// database `stories.sqlite` plus `<documents>/stories/`); screens and tests reach it through
/// `stageSetLibraryProvider`.
///
/// A stage set refers to library figures by id and tolerates missing ones: rendering and
/// playing skip them. Bytes of a missing file read as null.
abstract interface class StageSetLibrary {
  /// Emits after every write, so screens can reload.
  Stream<void> get changes;

  /// All stage sets, newest first.
  Future<List<StageSet>> stageSets();

  Future<StageSet?> stageSet(StageSetId id);

  /// Stores [set] (creates it, or replaces the stored one with its id): keeps a stored
  /// creation time, sets the update time to now and stores its tags. Flat images of screens
  /// that are gone are deleted; the others stay (they belong to their recipe, [flatId]).
  Future<StageSet> save(StageSet set);

  /// Whether a stored stage set shows the library figure [figureId] ([StageSet.usedFigures]). A
  /// stored stage set whose screens can't be read here (a newer version) counts as showing it if
  /// its stored screens mention the id at all, so a plate it may use is never taken as unused.
  Future<bool> showsFigure(String figureId);

  /// Replaces the tags of stage set [id] (normalized); the rest stays. Throws an
  /// [ArgumentError] for an unknown id.
  Future<StageSet> setTags(StageSetId id, List<String> tags);

  /// Deletes the stage set with its tags, flat images and their files. Unknown ids are ignored.
  Future<void> delete(StageSetId id);

  // Descriptions and the AI's analysis (plan stage-set-drafts, Decision 5): a table of their
  // own, apart from the stage set format.

  /// The stage set's description with its last analysis; null if there is none (or for an
  /// unknown id, or a row this version can't read).
  Future<StoredStageSetDescription?> description(StageSetId id);

  /// When each analysed stage set was last analysed (for the mark on its card).
  Future<Map<StageSetId, DateTime>> analysedStageSets();

  /// Stores [analysis] of stage set [id] (made at [analysedAt], default now) and applies it in
  /// one transaction ([applyStageSetAnalysis]): the title and the setting where empty (or still
  /// the previous analysis's) and not the family's, the description's summary and tags unless
  /// the family set them. Returns the stored description and the stage set as it is now. Throws
  /// an [ArgumentError] for an unknown id, and a [StateError] when the stored description was
  /// written by a newer app version (it is left as it is).
  Future<({StageSet set, StoredStageSetDescription stored})> applyAnalysis(
      StageSetId id, StageSetAnalysis analysis,
      {DateTime? analysedAt});

  /// Whether a description of stage set [id] could be stored now: false when its stored
  /// description was written by a newer app version ([applyAnalysis] would refuse it). Asked
  /// before a paid send (architecture review A8).
  Future<bool> canStoreDescription(StageSetId id);

  /// The family's edit of the description's [summary] or [tags] (null: unchanged); every field
  /// whose value changes is marked as the family's. Throws an [ArgumentError] for an unknown id,
  /// and a [StateError] for a stored description of a newer app version (left as it is).
  Future<StoredStageSetDescription> editDescription(StageSetId id,
      {String? Function()? summary, TagSet? tags});

  /// Undoes [field] back to its value before the AI, as the family's ([undoStageSetField]);
  /// nothing changes when it offers no undo. Returns the stage set and its description as they
  /// are now. Throws an [ArgumentError] for an unknown id.
  /// [afterRedo]: the field's last change in the open editor was a redo
  /// ([StoredStageSetDescription.canUndo]).
  Future<({StageSet set, StoredStageSetDescription? stored})> undoAnalysis(
      StageSetId id, StageSetField field,
      {bool afterRedo = false});

  /// Puts the AI's value of [field] back after an undo, as the family's ([redoStageSetField],
  /// plan exploration-fixes); nothing changes when it offers no redo. Returns the stage set and
  /// its description as they are now. Throws an [ArgumentError] for an unknown id.
  Future<({StageSet set, StoredStageSetDescription? stored})> redoAnalysis(
      StageSetId id, StageSetField field);

  /// Every tag in use on stage sets, with how many carry it: for suggestions.
  Future<List<TagCount>> allTags();

  /// The flat image stored for [slot] of [screen] of [id], but only if it was rendered from
  /// exactly [recipeJson]; null otherwise.
  Future<FlatId?> flatId(
      StageSetId id, ScreenId screen, FlatSlot slot, String recipeJson);

  /// Stores [jpeg] as the flat image of [slot] of [screen] of [id], rendered from [recipeJson],
  /// and deletes the previous flat image of that slot; null (nothing stored) if the stage set
  /// is gone. Throws an [ArgumentError] if [jpeg] is not a JPEG.
  Future<FlatId?> storeFlat(StageSetId id, ScreenId screen, FlatSlot slot,
      String recipeJson, Uint8List jpeg);

  /// The JPEG of a flat image; null if it is gone.
  Future<Uint8List?> flatBytes(FlatId flat);

  /// Whose flat image [flat] is: its stage set, screen and slot; null if it is gone (plan
  /// lights-and-toolkit: the stage reads a stored flat image's light layers by it).
  Future<({StageSetId set, ScreenId screen, FlatSlot slot})?> flatOwner(
      FlatId flat);

  /// Deletes every stage set and file.
  Future<void> deleteAll();
}
