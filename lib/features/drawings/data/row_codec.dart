// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:drift/drift.dart';

import '../domain/drawing.dart';
import '../domain/figure.dart';
import '../domain/figure_orientation.dart';
import '../domain/ids.dart';
import '../domain/scenery_layout.dart';
import 'drawings_database.dart';

// Maps between drift rows and domain types. The stored names are fixed strings, not Dart enum
// names, so renaming a Dart identifier never changes the database.

const _scanned = 'scanned';
const _withoutActors = 'without_actors';

Drawing drawingFromRow(DrawingRow row) => Drawing(
      id: DrawingId(row.id),
      createdAt: row.createdAt,
      widthPx: row.widthPx,
      heightPx: row.heightPx,
      origin: switch (row.origin) {
        _withoutActors => WithoutActors(DrawingId(row.sourceId!)),
        _ => const Scanned(),
      },
    );

DrawingsCompanion drawingToRow(Drawing drawing) => DrawingsCompanion.insert(
      id: drawing.id.value,
      widthPx: drawing.widthPx,
      heightPx: drawing.heightPx,
      origin: switch (drawing.origin) {
        Scanned() => _scanned,
        WithoutActors() => _withoutActors,
      },
      sourceId: Value(switch (drawing.origin) {
        Scanned() => null,
        WithoutActors(:final source) => source.value,
      }),
      createdAt: drawing.createdAt,
    );

// The one mapping of suggested roles (ADR-0011); schema v1 stored `character` for an actor.
const _roles = {
  SuggestedRole.actor: 'actor',
  SuggestedRole.prop: 'prop',
  SuggestedRole.scenery: 'scenery',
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

SuggestedRole _role(String stored) =>
    _decode(_roles, stored, SuggestedRole.actor);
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

Figure figureFromRow(FigureRow row) => Figure(
      id: FigureId(row.id),
      drawing: DrawingId(row.drawingId),
      role: _role(row.suggestedRole),
      name: row.name,
      speaks: row.speaks,
      orientation: _orientation(row.view, row.headingDeg),
      box:
          PixelBox(x: row.boxX, y: row.boxY, width: row.boxW, height: row.boxH),
      createdAt: row.createdAt,
    );

FiguresCompanion figureToRow(Figure figure) => FiguresCompanion.insert(
      id: figure.id.value,
      drawingId: figure.drawing.value,
      suggestedRole: _roles[figure.role]!,
      name: Value(figure.name),
      speaks: figure.speaks,
      view: _views[figure.orientation.view]!,
      headingDeg: Value(figure.orientation.headingDeg),
      boxX: figure.box.x,
      boxY: figure.box.y,
      boxW: figure.box.width,
      boxH: figure.box.height,
      createdAt: figure.createdAt,
    );

SceneryLayout layoutFromRow(LayoutRow row) => SceneryLayout(
      id: LayoutId(row.id),
      name: row.name,
      fill: _fillFromJson(jsonDecode(row.fillJson) as Map<String, Object?>),
      items: [
        for (final item in jsonDecode(row.itemsJson) as List<Object?>)
          _itemFromJson(item as Map<String, Object?>),
      ],
      createdAt: row.createdAt,
    );

SceneryLayoutsCompanion layoutToRow(SceneryLayout layout) =>
    SceneryLayoutsCompanion.insert(
      id: layout.id.value,
      name: Value(layout.name),
      fillJson: jsonEncode(_fillToJson(layout.fill)),
      itemsJson:
          jsonEncode([for (final item in layout.items) _itemToJson(item)]),
      createdAt: layout.createdAt,
    );

Map<String, Object?> _fillToJson(LayoutFill fill) => switch (fill) {
      SolidLayoutFill(:final argb) => {'type': 'solid', 'argb': argb},
      GradientLayoutFill(:final topArgb, :final bottomArgb) => {
          'type': 'gradient',
          'topArgb': topArgb,
          'bottomArgb': bottomArgb,
        },
    };

LayoutFill _fillFromJson(Map<String, Object?> json) => switch (json['type']) {
      'gradient' => GradientLayoutFill(
          topArgb: json['topArgb'] as int,
          bottomArgb: json['bottomArgb'] as int,
        ),
      _ => SolidLayoutFill(json['argb'] as int),
    };

Map<String, Object?> _itemToJson(LayoutItem item) => {
      'figure': item.figure.value,
      'x': item.x,
      'y': item.y,
      'scale': item.scale,
      'facing': _facings[item.facing],
    };

LayoutItem _itemFromJson(Map<String, Object?> json) => LayoutItem(
      figure: FigureId(json['figure'] as String),
      x: (json['x'] as num).toDouble(),
      y: (json['y'] as num).toDouble(),
      scale: (json['scale'] as num).toDouble(),
      facing: _facing(json['facing'] as String),
    );
