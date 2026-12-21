// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:drift/drift.dart';

import '../domain/background_plates.dart';
import '../domain/drawing.dart';
import '../domain/figure.dart';
import '../domain/figure_orientation.dart';
import '../domain/ids.dart';
import '../domain/saved_backdrop.dart';
import '../domain/scenery_layout.dart';
import 'drawings_database.dart';

// Maps between drift rows and domain types. The stored names are fixed strings, not Dart enum
// names, so renaming a Dart identifier never changes the database.

const _scanned = 'scanned';

/// The stored origin of an M2.5 actor-free drawing (deleted on open since schema v8).
const withoutActorsOrigin = 'without_actors';
const _withoutActors = withoutActorsOrigin;

/// The stored origin of a saved backdrop's flat image.
const backdropImageOrigin = 'backdrop_image';
const _backdropImage = backdropImageOrigin;

/// The drawing of [row]; [flatOf] is the backdrop whose flat image it is, if its origin is
/// `backdrop_image` (the link lives in `backdrops.flat_drawing_id`; an unlinked flat image reads
/// as one of an unknown backdrop).
/// [analysedAt] is when its scan record was made, if it has one.
Drawing drawingFromRow(DrawingRow row,
        {BackdropId? flatOf, DateTime? analysedAt}) =>
    Drawing(
      id: DrawingId(row.id),
      createdAt: row.createdAt,
      widthPx: row.widthPx,
      heightPx: row.heightPx,
      origin: switch (row.origin) {
        _withoutActors => WithoutActors(DrawingId(row.sourceId!)),
        _backdropImage => BackdropImage(flatOf ?? const BackdropId('')),
        _ => const Scanned(),
      },
      analysedAt: analysedAt,
    );

DrawingsCompanion drawingToRow(Drawing drawing) => DrawingsCompanion.insert(
      id: drawing.id.value,
      widthPx: drawing.widthPx,
      heightPx: drawing.heightPx,
      origin: switch (drawing.origin) {
        Scanned() => _scanned,
        WithoutActors() => _withoutActors,
        BackdropImage() => _backdropImage,
      },
      sourceId: Value(switch (drawing.origin) {
        Scanned() || BackdropImage() => null,
        WithoutActors(:final source) => source.value,
      }),
      createdAt: drawing.createdAt,
    );

// The one mapping of default roles (schema v8, ADR-0015 as amended).
const _roles = {
  DefaultRole.fixed: 'fixed',
  DefaultRole.movable: 'movable',
  DefaultRole.actor: 'actor',
};
// Layout items store the wanted look on stage (ADR-0012).
const _facings = {StageFacing.left: 'left', StageFacing.right: 'right'};

// The one mapping of figure views (ADR-0012); schema v2 stored `facing` (`left`/`right`).
const _views = {
  FigureView.side: 'side',
  FigureView.top: 'top',
  FigureView.front: 'front',
  FigureView.none: 'none',
};

T _decode<T>(Map<T, String> names, String stored, T fallback) => names.entries
    .firstWhere((e) => e.value == stored, orElse: () => MapEntry(fallback, ''))
    .key;

/// The stored default role [stored]; an unknown value reads as actor, like the 7 → 8
/// migration's fallback, so one odd row never hides the whole library.
DefaultRole defaultRoleFromStored(String stored) =>
    _decode(_roles, stored, DefaultRole.actor);

/// [role] as stored.
String defaultRoleToStored(DefaultRole role) => _roles[role]!;

StageFacing _facing(String stored) =>
    _decode(_facings, stored, StageFacing.right);

/// A stored orientation; a combination the model doesn't allow reads as side/right.
FigureOrientation _orientation(String view, int? headingDeg) {
  try {
    return FigureOrientation.of(
        _decode(_views, view, FigureView.side), headingDeg);
  } on ArgumentError {
    return FigureOrientation.sideRight;
  }
}

// The one mapping of plate recipes (schema v7, ADR-0015); an unknown one is rejected.
const _allCutOutsRemoved = 'all';
const _chosenRemoved = 'chosen';

/// The plate recipe stored as [plate] and [removedJson] (null for a cut-out). Throws a
/// [FormatException] for an unknown value or a `chosen` plate without its list.
PlateRecipe? plateFromStored(String? plate, String? removedJson) =>
    switch (plate) {
      null => null,
      _allCutOutsRemoved => const AllCutOutsRemoved(),
      _chosenRemoved when removedJson == null => throw const FormatException(
          'A chosen plate without its removed figures'),
      _chosenRemoved => ChosenRemoved([
          for (final id in jsonDecode(removedJson!) as List<Object?>)
            FigureId(id as String),
        ]),
      final other => throw FormatException('Unknown plate recipe', other),
    };

/// [recipe] as stored: the `plate` text and the `plate_removed_json` list.
(String?, String?) plateToStored(PlateRecipe? recipe) => switch (recipe) {
      null => (null, null),
      AllCutOutsRemoved() => (_allCutOutsRemoved, null),
      ChosenRemoved(:final removed) => (
          _chosenRemoved,
          jsonEncode([for (final id in removed) id.value]..sort()),
        ),
    };

// The one mapping of the fields the family set (schema v9, plan ai-scan); an unknown name is
// left out (a newer app's field this one doesn't know).
const _figureFields = {
  FigureField.name: 'name',
  FigureField.defaultRole: 'defaultRole',
  FigureField.makesSounds: 'makesSounds',
  FigureField.orientation: 'orientation',
};

/// The stored `family_edited` list.
Set<FigureField> familyEditedFromStored(String stored) => {
      for (final name in stored.split(','))
        for (final MapEntry(:key, :value) in _figureFields.entries)
          if (value == name.trim()) key,
    };

/// [fields] as stored, in a fixed order.
String familyEditedToStored(Set<FigureField> fields) => [
      for (final field in FigureField.values)
        if (fields.contains(field)) _figureFields[field],
    ].join(',');

Figure figureFromRow(FigureRow row, {List<String> tags = const []}) => Figure(
      id: FigureId(row.id),
      drawing: DrawingId(row.drawingId),
      defaultRole: defaultRoleFromStored(row.defaultRole),
      name: row.name,
      makesSounds: row.makesSounds,
      orientation: _orientation(row.view, row.headingDeg),
      box:
          PixelBox(x: row.boxX, y: row.boxY, width: row.boxW, height: row.boxH),
      createdAt: row.createdAt,
      tags: tags,
      plate: plateFromStored(row.plate, row.plateRemovedJson),
      familyEdited: familyEditedFromStored(row.familyEdited),
      foundByAi: row.foundByAi,
    );

/// [figure]'s row; [saveOrder] is the save order of a written row (`figures.save_order`), absent
/// for an update that keeps the row's place.
FiguresCompanion figureToRow(Figure figure, {int? saveOrder}) {
  final (plate, removed) = plateToStored(figure.plate);
  return FiguresCompanion(
    id: Value(figure.id.value),
    drawingId: Value(figure.drawing.value),
    defaultRole: Value(defaultRoleToStored(figure.defaultRole)),
    name: Value(figure.name),
    makesSounds: Value(figure.makesSounds),
    view: Value(_views[figure.orientation.view]!),
    headingDeg: Value(figure.orientation.headingDeg),
    boxX: Value(figure.box.x),
    boxY: Value(figure.box.y),
    boxW: Value(figure.box.width),
    boxH: Value(figure.box.height),
    createdAt: Value(figure.createdAt),
    plate: Value(plate),
    plateRemovedJson: Value(removed),
    familyEdited: Value(familyEditedToStored(figure.familyEdited)),
    foundByAi: Value(figure.foundByAi),
    saveOrder: saveOrder == null ? const Value.absent() : Value(saveOrder),
  );
}

// Saved backdrops (ADR-0013). Choices are stored as fixed strings; an unknown one is rejected
// (a later version may add `live`), never read as a default.
const _choices = {
  BaseFigureChoice.keep: 'keep',
  BaseFigureChoice.remove: 'remove',
};

/// The stored choice [stored]. Throws a [FormatException] for an unknown value.
BaseFigureChoice choiceFromStored(String stored) => _choices.entries
    .firstWhere((e) => e.value == stored,
        orElse: () => throw FormatException('Unknown figure choice', stored))
    .key;

SavedBackdrop backdropFromRow(BackdropRow row,
        {List<String> tags = const []}) =>
    SavedBackdrop(
      id: BackdropId(row.id),
      name: row.name,
      base: baseFromJson(jsonDecode(row.baseJson) as Map<String, Object?>),
      items: [
        for (final item in jsonDecode(row.itemsJson) as List<Object?>)
          _itemFromJson(item as Map<String, Object?>),
      ],
      flat: row.flatDrawingId == null ? null : DrawingId(row.flatDrawingId!),
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      tags: tags,
    );

/// Throws a [FormatException] for an unknown base type or choice.
BackdropBase baseFromJson(Map<String, Object?> json) => switch (json['type']) {
      'paper' => PaperBase(_fillFromJson(json['fill'] as Map<String, Object?>)),
      'drawing' => DrawingBase(DrawingId(json['drawing'] as String), {
          for (final MapEntry(:key, :value)
              in (json['choices'] as Map<String, Object?>).entries)
            FigureId(key): choiceFromStored(value as String),
        }),
      final type => throw FormatException('Unknown backdrop base', type),
    };

/// Schema v3 → v4: a layout's `fill_json` as the `base_json` of a paper base.
String paperBaseJsonFromLayoutFill(String fillJson) =>
    jsonEncode({'type': 'paper', 'fill': jsonDecode(fillJson)});

/// Schema v3 → v4: a layout's `items_json` with a new stable id per item.
String itemsJsonWithIds(String itemsJson) => jsonEncode([
      for (final item in jsonDecode(itemsJson) as List<Object?>)
        {'id': newRandomId(), ...(item as Map<String, Object?>)},
    ]);

LayoutFill _fillFromJson(Map<String, Object?> json) => switch (json['type']) {
      'gradient' => GradientLayoutFill(
          topArgb: json['topArgb'] as int,
          bottomArgb: json['bottomArgb'] as int,
        ),
      _ => SolidLayoutFill(json['argb'] as int),
    };

LayoutItem _itemFromJson(Map<String, Object?> json) => LayoutItem(
      id: BackdropItemId(json['id'] as String),
      figure: FigureId(json['figure'] as String),
      x: (json['x'] as num).toDouble(),
      y: (json['y'] as num).toDouble(),
      scale: (json['scale'] as num).toDouble(),
      facing: _facing(json['facing'] as String),
    );
