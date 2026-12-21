// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:drift/drift.dart';

import '../domain/background_plates.dart';
import '../domain/drawing.dart';
import '../domain/drawing_library.dart';
import '../domain/figure.dart';
import '../domain/figure_orientation.dart';
import '../domain/ids.dart';
import 'drawings_database.dart';
import 'row_codec.dart';

part 'library_access.g.dart';

/// The library's own rows in `drawings.sqlite` (architecture review A11): drawings, figures
/// (cut-outs and background plates) and the figures' tags. Only this accessor queries these
/// tables; the other accessors and [DriftDrawingLibrary] go through it. It writes no files and
/// opens no transaction: its callers run it inside theirs.
@DriftAccessor(tables: [Drawings, Figures, FigureTags])
class LibraryAccess extends DatabaseAccessor<DrawingsDatabase>
    with _$LibraryAccessMixin {
  LibraryAccess(super.attachedDatabase);

  // Drawings.

  Future<void> insertDrawing(Drawing drawing) =>
      into(drawings).insert(drawingToRow(drawing));

  /// Every drawing's row, newest first ([oldestFirst]: oldest first); [measurable]: without the
  /// saved backdrops' flat images.
  Future<List<DrawingRow>> drawingRows(
      {bool oldestFirst = false, bool measurable = false}) {
    final mode = oldestFirst ? OrderingMode.asc : OrderingMode.desc;
    final query = select(drawings)
      ..orderBy([
        (t) => OrderingTerm(expression: t.createdAt, mode: mode),
        (t) => OrderingTerm(expression: t.rowId, mode: mode),
      ]);
    if (measurable) {
      query.where((t) => t.origin.equals(backdropImageOrigin).not());
    }
    return query.get();
  }

  Future<DrawingRow?> drawingRow(DrawingId id) =>
      (select(drawings)..where((t) => t.id.equals(id.value))).getSingleOrNull();

  /// [id] (if it exists) and every drawing derived from it, transitively.
  Future<List<String>> drawingTree(DrawingId id) async {
    final ids = <String>[];
    var frontier = [id.value];
    while (frontier.isNotEmpty) {
      final found = await (select(drawings)..where((t) => t.id.isIn(frontier)))
          .map((row) => row.id)
          .get();
      ids.addAll(found);
      frontier = await (select(drawings)..where((t) => t.sourceId.isIn(found)))
          .map((row) => row.id)
          .get();
    }
    return ids;
  }

  /// The ids of the drawings stored with [origin] (`row_codec.dart`).
  Future<List<String>> drawingIdsOfOrigin(String origin) =>
      (select(drawings)..where((t) => t.origin.equals(origin)))
          .map((row) => row.id)
          .get();

  /// Deletes the drawings [ids]; their figures (with every row linked to them) and derived
  /// drawings go with them by cascade.
  Future<void> deleteDrawings(List<String> ids) =>
      (delete(drawings)..where((t) => t.id.isIn(ids))).go();

  // Figures.

  /// The figures (of [drawing], else of every drawing) in the order they were saved
  /// (`save_order`), with their tags; plates only [withPlates].
  Future<List<Figure>> readFigures(
      {DrawingId? drawing, bool withPlates = false}) async {
    final query = select(figures)
      ..orderBy([
        (t) => OrderingTerm.asc(t.saveOrder),
        (t) => OrderingTerm.asc(t.rowId),
      ]);
    if (drawing != null) {
      query.where((t) => t.drawingId.equals(drawing.value));
    }
    if (!withPlates) query.where((t) => t.plate.isNull());
    final rows = await query.get();
    final tags = await _tags(drawing == null ? null : rows);
    return [
      for (final row in rows)
        figureFromRow(row, tags: tags[row.id] ?? const []),
    ];
  }

  Future<Figure?> readFigure(FigureId id) async {
    final row = await (select(figures)..where((t) => t.id.equals(id.value)))
        .getSingleOrNull();
    if (row == null) return null;
    return figureFromRow(row, tags: (await _tags([row]))[row.id] ?? const []);
  }

  /// The ids of the figures (plates included) of the drawings [drawingIds].
  Future<List<String>> figureIdsOf(List<String> drawingIds) =>
      (select(figures)..where((t) => t.drawingId.isIn(drawingIds)))
          .map((row) => row.id)
          .get();

  /// The figures of [ids] that belong to [drawing] and still have the box [boxes] gives them.
  Future<Set<String>> withBoxes(
      DrawingId drawing, Map<FigureId, PixelBox> boxes) async {
    final rows = await (select(figures)
          ..where((t) =>
              t.drawingId.equals(drawing.value) &
              t.id.isIn([for (final id in boxes.keys) id.value])))
        .get();
    return {
      for (final row in rows)
        if (figureFromRow(row).box == boxes[FigureId(row.id)]) row.id,
    };
  }

  /// [drawing]'s row; an [ArgumentError] if it is unknown or a draft's box doesn't fit in it.
  Future<DrawingRow> _ownerOf(
      DrawingId drawing, List<FigureDraft> drafts) async {
    final owner = await drawingRow(drawing);
    if (owner == null) throw ArgumentError('Unknown drawing: ${drawing.value}');
    for (final draft in drafts) {
      if (!draft.box.fitsIn(owner.widthPx, owner.heightPx)) {
        throw ArgumentError(
            '${draft.box} lies outside the ${owner.widthPx} × ${owner.heightPx} drawing');
      }
    }
    return owner;
  }

  /// The rows of [DrawingLibrary.saveFigures]: [drawing]'s cut-outs become [drafts] (under
  /// [ids]), in that order. A kept figure's row is updated in place, so every row linked to it
  /// (tags, metadata, the parts and assessment records, whatever a newer version added) stays;
  /// only the removed figures' rows go, theirs by cascade. Returns the saved figures and the ids
  /// of the removed ones.
  Future<(List<Figure>, Set<FigureId>)> saveCutOuts(DrawingId drawing,
      List<FigureId> ids, List<FigureDraft> drafts, DateTime now) async {
    await _ownerOf(drawing, drafts);
    final existing = {
      for (final figure in await readFigures(drawing: drawing))
        figure.id: figure,
    };
    final keptIds = <FigureId>{};
    for (final draft in drafts) {
      if (draft.id case final id?) {
        if (!existing.containsKey(id)) {
          throw ArgumentError('Not a figure of this drawing: ${id.value}');
        }
        if (!keptIds.add(id)) {
          throw ArgumentError('Figure listed twice: ${id.value}');
        }
      }
    }
    final saved = [
      for (var i = 0; i < drafts.length; i++)
        _withMarks(
            Figure(
              id: ids[i],
              drawing: drawing,
              defaultRole: drafts[i].defaultRole,
              name: drafts[i].name,
              makesSounds: drafts[i].makesSounds,
              orientation: drafts[i].orientation,
              box: drafts[i].box,
              createdAt: existing[ids[i]]?.createdAt ?? now,
              tags: existing[ids[i]]?.tags ?? const [],
              foundByAi:
                  drafts[i].foundByAi || (existing[ids[i]]?.foundByAi ?? false),
            ),
            drafts[i].familyEdited,
            existing[ids[i]]),
    ];
    final removed = existing.keys.where((id) => !keptIds.contains(id)).toSet();
    await _writeCutOuts(saved, existing.keys.toSet(), removed);
    return (saved, removed);
  }

  /// [figure] with the family's marks: [marks] (the draft's), and for a kept figure
  /// ([previous]) its own plus every field whose value changes.
  static Figure _withMarks(
          Figure figure, Set<FigureField> marks, Figure? previous) =>
      figure.withFamilyEdited({
        ...marks,
        if (previous != null) ...previous.familyEdited,
        if (previous != null) ...previous.changedFields(figure),
      });

  /// The rows of [DrawingLibrary.addFigures]: [drafts] as new cut-outs of [drawing] under
  /// [ids].
  Future<List<Figure>> addCutOuts(DrawingId drawing, List<FigureId> ids,
      List<FigureDraft> drafts, DateTime now) async {
    await _ownerOf(drawing, drafts);
    final added = [
      for (var i = 0; i < drafts.length; i++)
        Figure(
          id: ids[i],
          drawing: drawing,
          defaultRole: drafts[i].defaultRole,
          name: drafts[i].name,
          makesSounds: drafts[i].makesSounds,
          orientation: drafts[i].orientation,
          box: drafts[i].box,
          createdAt: now,
          familyEdited: drafts[i].familyEdited,
          foundByAi: drafts[i].foundByAi,
        ),
    ];
    await _insertFigures(added);
    return added;
  }

  /// The row of [DrawingLibrary.storePlate]: [drawing]'s plate with [recipe], replacing the
  /// plate [replace] or (for [AllCutOutsRemoved]) the automatic plate, else new under [newId].
  /// A replaced plate keeps its id, name, tags and marks.
  Future<Figure> writePlate(DrawingId drawing, PlateRecipe recipe,
      {FigureId? replace,
      required FigureId newId,
      required PixelBox box,
      required DateTime now}) async {
    final plates = await readFigures(drawing: drawing, withPlates: true);
    final automatic = plates.where((f) => f.isAutomaticPlate).firstOrNull;
    Figure? previous;
    if (replace != null) {
      previous = plates.where((f) => f.id == replace && f.isPlate).firstOrNull;
      if (previous == null) {
        throw ArgumentError('Not a plate of this drawing: ${replace.value}');
      }
    } else if (recipe is AllCutOutsRemoved) {
      previous = automatic;
    }
    if (previous != null &&
        previous.isAutomaticPlate != (recipe is AllCutOutsRemoved)) {
      throw ArgumentError('The automatic plate keeps its recipe');
    }
    if (previous == null && recipe is AllCutOutsRemoved && automatic != null) {
      throw ArgumentError('The drawing has an automatic plate');
    }
    final plate = Figure(
      id: previous?.id ?? newId,
      drawing: drawing,
      defaultRole: DefaultRole.fixed,
      name: previous?.name,
      makesSounds: false,
      orientation: FigureOrientation.none,
      box: box,
      createdAt: previous?.createdAt ?? now,
      tags: previous?.tags ?? const [],
      plate: recipe,
      // The family's name stays theirs (the AI scan never overwrites it).
      familyEdited: previous?.familyEdited ?? const {},
    );
    if (previous == null) {
      await _insertFigures([plate]);
    } else {
      // In place: the plate keeps its rows (tags, metadata) and its place in the save order.
      await writeFigure(plate);
    }
    return plate;
  }

  /// Writes [saved] (a drawing's cut-outs in their new order): a kept one ([existing]) is updated
  /// in place, a new one inserted, each with the next save order in this order (as a re-insert
  /// would have ordered them); the [removed] ones are deleted. Plates stay.
  Future<void> _writeCutOuts(
      List<Figure> saved, Set<FigureId> existing, Set<FigureId> removed) async {
    if (removed.isNotEmpty) {
      await (delete(figures)
            ..where((t) => t.id.isIn([for (final id in removed) id.value])))
          .go();
    }
    var order = await _nextSaveOrder();
    for (final figure in saved) {
      final row = figureToRow(figure, saveOrder: order++);
      if (existing.contains(figure.id)) {
        await (update(figures)..where((t) => t.id.equals(figure.id.value)))
            .write(row);
      } else {
        await into(figures).insert(row);
      }
    }
  }

  /// Inserts [added] (new figures) after every saved figure, in this order.
  Future<void> _insertFigures(List<Figure> added) async {
    final first = await _nextSaveOrder();
    await batch((batch) => batch.insertAll(figures, [
          for (final (i, figure) in added.indexed)
            figureToRow(figure, saveOrder: first + i),
        ]));
  }

  /// The save order after every stored figure's.
  Future<int> _nextSaveOrder() async {
    final last = figures.saveOrder.max();
    final row = await (selectOnly(figures)..addColumns([last])).getSingle();
    return (row.read(last) ?? 0) + 1;
  }

  /// Writes [figure]'s fields in place; its save order and every row linked to it stay.
  Future<void> writeFigure(Figure figure) =>
      (update(figures)..where((t) => t.id.equals(figure.id.value)))
          .write(figureToRow(figure));

  /// Deletes [id]'s row; every row linked to it (tags, metadata, the parts and assessment
  /// records) goes with it by cascade.
  Future<void> deleteFigure(FigureId id) =>
      (delete(figures)..where((t) => t.id.equals(id.value))).go();

  // Tags.

  Future<void> replaceTags(FigureId id, List<String> tags) async {
    await (delete(figureTags)..where((t) => t.figureId.equals(id.value))).go();
    await batch((batch) => batch.insertAll(figureTags, [
          for (final tag in tags)
            FigureTagsCompanion.insert(figureId: id.value, tag: tag),
        ]));
  }

  /// Every figure's tags, one entry per figure carrying it (an item's tags are unique
  /// case-insensitively).
  Future<List<String>> allTagValues() =>
      select(figureTags).map((row) => row.tag).get();

  /// The tags of the figures of [rows] (null: of every figure), by figure id.
  Future<Map<String, List<String>>> _tags(List<FigureRow>? rows) async {
    final query = select(figureTags);
    if (rows != null) {
      query.where((t) => t.figureId.isIn([for (final row in rows) row.id]));
    }
    final tags = <String, List<String>>{};
    for (final row in await query.get()) {
      (tags[row.figureId] ??= []).add(row.tag);
    }
    return tags;
  }

  /// Deletes every drawing, figure and tag.
  Future<void> deleteAll() async {
    await delete(figureTags).go();
    await delete(figures).go();
    await delete(drawings).go();
  }
}
