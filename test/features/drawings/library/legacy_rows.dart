// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/row_codec.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';

/// Inserts an M2.5 actor-free version of [source] as a row (no files): the library no longer
/// adds those through the port (plan default-roles), but tests still need a drawing that is
/// not scanned.
Future<DrawingId> insertActorFree(DrawingsDatabase db, DrawingId source) async {
  final id = DrawingId(newRandomId());
  await db.into(db.drawings).insert(drawingToRow(Drawing(
      id: id,
      createdAt: DateTime.utc(2026, 12, 1),
      widthPx: 400,
      heightPx: 300,
      origin: WithoutActors(source))));
  return id;
}
