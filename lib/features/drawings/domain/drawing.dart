// SPDX-License-Identifier: AGPL-3.0-or-later

import 'ids.dart';

/// A cropped sheet of paper, or an image derived from one.
///
/// A scanned drawing is never overwritten: its figures keep their boxes in its pixels and their
/// masks, so the original setup (which figure stood where) can always be rebuilt from the store.
final class Drawing {
  const Drawing({
    required this.id,
    required this.createdAt,
    required this.widthPx,
    required this.heightPx,
    this.origin = const Scanned(),
  });

  final DrawingId id;
  final DateTime createdAt;
  final int widthPx;
  final int heightPx;
  final DrawingOrigin origin;
}

/// Where a drawing comes from.
sealed class DrawingOrigin {
  const DrawingOrigin();
}

/// A photographed and cropped sheet of paper.
final class Scanned extends DrawingOrigin {
  const Scanned();

  @override
  bool operator ==(Object other) => other is Scanned;

  @override
  int get hashCode => (Scanned).hashCode;
}

/// The [source] drawing with its actors painted out (an actor-free backdrop). Deleting the
/// source deletes it too.
final class WithoutActors extends DrawingOrigin {
  const WithoutActors(this.source);

  final DrawingId source;

  @override
  bool operator ==(Object other) =>
      other is WithoutActors && other.source == source;

  @override
  int get hashCode => source.hashCode;
}
