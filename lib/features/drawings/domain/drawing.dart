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
    this.analysedAt,
  });

  final DrawingId id;
  final DateTime createdAt;
  final int widthPx;
  final int heightPx;
  final DrawingOrigin origin;

  /// When the AI scan last analysed it (its scan record); null if never.
  final DateTime? analysedAt;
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

/// An M2.5 actor-free backdrop: the [source] drawing with its actors painted out. No longer
/// made (background plates replaced it, ADR-0015); the library deletes the remaining ones when it
/// is first used (plan default-roles). Deleting the source deletes it too.
final class WithoutActors extends DrawingOrigin {
  const WithoutActors(this.source);

  final DrawingId source;

  @override
  bool operator ==(Object other) =>
      other is WithoutActors && other.source == source;

  @override
  int get hashCode => source.hashCode;
}

/// The flattened image of the saved backdrop [backdrop] (ADR-0013): what the stage plays.
/// Deleting the backdrop deletes it; an edit replaces it.
final class BackdropImage extends DrawingOrigin {
  const BackdropImage(this.backdrop);

  final BackdropId backdrop;

  @override
  bool operator ==(Object other) =>
      other is BackdropImage && other.backdrop == backdrop;

  @override
  int get hashCode => backdrop.hashCode;
}
