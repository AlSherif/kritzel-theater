// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'actor_free.dart';
import 'drawing.dart';
import 'drawing_library.dart';
import 'figure.dart';
import 'ids.dart';

/// How a background plate was made (ADR-0015): a plate is a figure showing its whole drawing
/// with figures painted out and the holes filled from their surroundings.
sealed class PlateRecipe {
  const PlateRecipe();
}

/// The drawing's automatic plate: every cut-out painted out. Exactly one per scanned drawing,
/// re-rendered under the same id whenever the drawing's cut-outs are saved; deleted only with
/// its drawing.
final class AllCutOutsRemoved extends PlateRecipe {
  const AllCutOutsRemoved();

  @override
  bool operator ==(Object other) => other is AllCutOutsRemoved;

  @override
  int get hashCode => (AllCutOutsRemoved).hashCode;

  @override
  String toString() => 'AllCutOutsRemoved()';
}

/// A plate made on request with the [removed] figures painted out: a snapshot (it doesn't
/// follow later edits) that may be deleted.
final class ChosenRemoved extends PlateRecipe {
  ChosenRemoved(Iterable<FigureId> removed)
      : removed = Set.unmodifiable(removed);

  final Set<FigureId> removed;

  @override
  bool operator ==(Object other) =>
      other is ChosenRemoved &&
      other.removed.length == removed.length &&
      other.removed.containsAll(removed);

  @override
  int get hashCode =>
      Object.hashAllUnordered([for (final id in removed) id.value]);

  @override
  String toString() =>
      'ChosenRemoved({${[for (final id in removed) id.value].join(', ')}})';
}

/// How many times a plate is painted again when the drawing's figures change while painting.
const plateAttempts = 3;

/// Background plates of the library's scanned drawings (ADR-0015): paints them with the
/// [ActorRemover] and stores them with [DrawingLibrary.storePlate].
///
/// Concurrent calls for the same drawing and the same figures share one run. Figures that change
/// while a plate is painted or stored (the review saves) are read again and the plate painted
/// and stored again, at most [plateAttempts] times: a run checks the figures *after* storing, so
/// the last plate stored always matches the figures, also when another run (another instance,
/// the backfill) stored an older one meanwhile. A call that joins a run is covered by a check
/// made after it (the run checks once more if a call came during its check), and once a run
/// has passed its last check, a new call starts a new run, so a caller that changed the figures
/// before calling never gets an older plate (code review of plan library-polish).
final class BackgroundPlates {
  BackgroundPlates(this._library, this._remover);

  final DrawingLibrary _library;
  final ActorRemover _remover;
  final _pending = <String, Future<Object?>>{};

  /// The calls per pending run's key, to see one that came during a check.
  final _calls = <String, int>{};

  /// The drawing's automatic plate, made or re-rendered now: the drawing with every cut-out that
  /// has a mask painted out; a drawing without cut-outs gets a plate equal to its image. Null if
  /// [drawing] is unknown, not a scanned drawing, its image is missing or its figures kept
  /// changing.
  Future<Figure?> refresh(DrawingId drawing) =>
      _shared('refresh ${drawing.value}', () => _refresh(drawing));

  /// The drawing with the [removed] figures (those of its cut-outs that have a mask) painted
  /// out, as JPEG; nothing is stored. The drawing's image if none of them is one of its
  /// cut-outs; null if the drawing is unknown, not scanned or its image is missing.
  Future<Uint8List?> preview(DrawingId drawing, Set<FigureId> removed) =>
      _shared('preview ${_key(drawing, removed)}', () async {
        final source = await _source(drawing);
        if (source == null) return null;
        final painted = await _paint(drawing, source, removed);
        return painted?.jpeg;
      });

  /// A new plate with the [removed] figures painted out ([ChosenRemoved], restricted to the
  /// drawing's cut-outs that have a mask), or the automatic plate, refreshed, if [removed]
  /// covers every cut-out. An empty [removed] keeps the whole image: a plate with nothing
  /// painted out (owner, 2026-12-14: a stage set from an image needs no cut). Null like
  /// [refresh], and if none of a non-empty [removed] would be painted out (nothing is stored
  /// then).
  Future<Figure?> makePlate(DrawingId drawing, Set<FigureId> removed) async {
    final cutOuts = {
      for (final figure in await _library.figures(drawing: drawing)) figure.id,
    };
    if (cutOuts.every(removed.contains)) return refresh(drawing);
    final keepAll = removed.isEmpty;
    return _shared(
        'make ${_key(drawing, removed)}',
        () => _store('make ${_key(drawing, removed)}', drawing, removed,
                (painted) {
              if (painted.isEmpty && !keepAll) return null;
              return ChosenRemoved(painted);
            }));
  }

  /// Deletes the plate [plate] made on request ([ChosenRemoved]) with its files, e.g. once no
  /// stage set uses it (stage sets that still show it skip it). Unknown ids are ignored. Throws an
  /// [ArgumentError] for a cut-out and for a drawing's automatic plate ([AllCutOutsRemoved]),
  /// which goes only with its drawing.
  Future<void> deletePlate(FigureId plate) async {
    final figure = await _library.figure(plate);
    if (figure == null) return;
    if (figure.plate is! ChosenRemoved) {
      throw ArgumentError('Not a plate made on request: ${plate.value}');
    }
    await _library.deleteFigure(plate);
  }

  /// Paints again, in place, every plate made on request of [drawing] whose recipe names a
  /// figure that is no longer one of the drawing's cut-outs (ADR-0034): the plate keeps its id
  /// (stage sets that show it need no change), its recipe loses the gone figures, and its
  /// picture shows the drawing again where they were; a plate left with no figure painted out
  /// shows the whole drawing. The snapshot rule stays for everything else: a plate does not
  /// follow new cut-outs or edited masks. Returns the plates painted again; none for an unknown
  /// or not scanned drawing. Calls for one drawing run one after another, each reading the
  /// figures anew, so a figure that went during a run is seen by the next. Throws when a plate
  /// can't be painted or stored (the caller keeps its mark and it is redone at the next start).
  Future<List<Figure>> forgetGone(DrawingId drawing) {
    final before = _forgetting[drawing] ?? Future<void>.value();
    final run = before.then((_) => _forgetGone(drawing));
    late final Future<void> settled;
    settled = run.then<void>((_) {}, onError: (Object _) {}).whenComplete(() {
      if (identical(_forgetting[drawing], settled)) _forgetting.remove(drawing);
    });
    _forgetting[drawing] = settled;
    return run;
  }

  /// The runs of [forgetGone] per drawing, one after another.
  final _forgetting = <DrawingId, Future<void>>{};

  /// Whether [plate] is one made on request whose recipe names a figure not in [cutOuts].
  static bool namesGone(Figure plate, Set<FigureId> cutOuts) =>
      switch (plate.plate) {
        ChosenRemoved(:final removed) => !cutOuts.containsAll(removed),
        _ => false,
      };

  Future<List<Figure>> _forgetGone(DrawingId drawing) async {
    final all = await _library.figures(drawing: drawing, withPlates: true);
    final cutOuts = {
      for (final figure in all)
        if (!figure.isPlate) figure.id,
    };
    // Mostly nothing to do: the drawing is read only when a plate names a gone figure.
    if (!all.any((f) => namesGone(f, cutOuts))) return const [];
    final source = await _source(drawing);
    if (source == null) return const [];
    final again = <Figure>[];
    for (final plate in all) {
      final recipe = plate.plate;
      if (recipe is! ChosenRemoved) continue;
      final kept = recipe.removed.intersection(cutOuts);
      if (kept.length == recipe.removed.length) continue;
      final painted = await _paint(drawing, source, kept);
      if (painted == null) {
        throw StateError('The figures of ${drawing.value} kept changing');
      }
      // The recipe names what still exists, also a cut-out whose mask is missing now: only a
      // figure that is gone leaves it.
      again.add(await _library.storePlate(
          drawing, painted.jpeg, ChosenRemoved(kept),
          replace: plate.id));
    }
    return again;
  }

  Future<T> _shared<T>(String key, Future<T> Function() run) {
    _calls[key] = (_calls[key] ?? 0) + 1;
    var future = _pending[key];
    if (future == null) {
      late final Future<Object?> started;
      // A block body: whenComplete would wait for a returned future, here the run itself.
      started = run().whenComplete(() {
        if (identical(_pending[key], started)) _closed(key);
      });
      _pending[key] = future = started;
    }
    return future.then((value) => value as T);
  }

  /// Ends the sharing of [key]'s run: a later call starts a new one.
  void _closed(String key) {
    _pending.remove(key);
    _calls.remove(key);
  }

  static String _key(DrawingId drawing, Set<FigureId> removed) {
    final ids = [for (final id in removed) id.value]..sort();
    return '${drawing.value} ${ids.join(',')}';
  }

  Future<Figure?> _refresh(DrawingId drawing) => _store(
      'refresh ${drawing.value}',
      drawing,
      null,
      (_) => const AllCutOutsRemoved());

  /// Paints the cut-outs of [drawing] in [removed] (null: all) out and stores the plate with the
  /// recipe [recipeOf] gives for the ids painted out (null: nothing stored); paints and stores
  /// again while the cut-outs changed meanwhile (checked after storing; a replaced plate keeps
  /// its id). The plate stored last, or null.
  Future<Figure?> _store(String key, DrawingId drawing, Set<FigureId>? removed,
      PlateRecipe? Function(Set<FigureId> painted) recipeOf) async {
    final source = await _source(drawing);
    if (source == null) return null;
    Figure? stored;
    for (var attempt = 0; attempt < plateAttempts; attempt++) {
      final painted = await _paint(drawing, source, removed);
      if (painted == null) return null;
      final recipe = recipeOf(painted.removed);
      if (recipe == null) return null;
      stored = await _library.storePlate(drawing, painted.jpeg, recipe,
          replace: recipe is ChosenRemoved ? stored?.id : null);
      while (true) {
        final calls = _calls[key];
        if (!_same(painted.cutouts, await _cutouts(drawing, removed))) break;
        // A call that came during the check may have changed the figures just before: check
        // again for it. Otherwise done, and no later call joins this run (synchronously here).
        if (_calls[key] == calls) {
          _closed(key);
          return stored;
        }
      }
    }
    return null;
  }

  /// The image of [drawing] if it is a scanned drawing.
  Future<Uint8List?> _source(DrawingId drawing) async {
    final found = await _library.drawing(drawing);
    if (found == null || found.origin is! Scanned) return null;
    return _library.drawingBytes(drawing);
  }

  /// [jpeg] with the cut-outs of [drawing] in [removed] (null: all) painted out, and the ids
  /// that were; null if the figures kept changing.
  Future<
          ({
            Uint8List jpeg,
            Set<FigureId> removed,
            List<({FigureId id, ActorCutout cutout})> cutouts,
          })?>
      _paint(DrawingId drawing, Uint8List jpeg, Set<FigureId>? removed) async {
    for (var attempt = 0; attempt < plateAttempts; attempt++) {
      final cutouts = await _cutouts(drawing, removed);
      if (cutouts.isEmpty) {
        return (jpeg: jpeg, removed: <FigureId>{}, cutouts: cutouts);
      }
      final painted = await _remover
          .removeActors(jpeg, [for (final c in cutouts) c.cutout]);
      if (!_same(cutouts, await _cutouts(drawing, removed))) continue;
      return (
        jpeg: painted,
        removed: {for (final c in cutouts) c.id},
        cutouts: cutouts,
      );
    }
    return null;
  }

  /// The cut-outs of [drawing] in [removed] (null: all) whose mask file exists.
  Future<List<({FigureId id, ActorCutout cutout})>> _cutouts(
      DrawingId drawing, Set<FigureId>? removed) async {
    final cutouts = <({FigureId id, ActorCutout cutout})>[];
    for (final figure in await _library.figures(drawing: drawing)) {
      if (removed != null && !removed.contains(figure.id)) continue;
      final mask = await _library.maskBytes(figure.id);
      if (mask != null) {
        cutouts.add((id: figure.id, cutout: (box: figure.box, maskPng: mask)));
      }
    }
    return cutouts;
  }

  static bool _same(List<({FigureId id, ActorCutout cutout})> a,
      List<({FigureId id, ActorCutout cutout})> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id || a[i].cutout.box != b[i].cutout.box) {
        return false;
      }
      final x = a[i].cutout.maskPng, y = b[i].cutout.maskPng;
      if (x.length != y.length) return false;
      for (var j = 0; j < x.length; j++) {
        if (x[j] != y[j]) return false;
      }
    }
    return true;
  }
}

/// [figures] (in saved order) with each drawing's background plates moved before its cut-outs,
/// at the place of the drawing's first figure; otherwise in the same order.
List<Figure> platesFirst(List<Figure> figures) {
  final firstOf = <DrawingId, int>{};
  for (final (i, f) in figures.indexed) {
    firstOf.putIfAbsent(f.drawing, () => i);
  }
  final indexed = [...figures.indexed];
  indexed.sort((a, b) {
    final byDrawing = firstOf[a.$2.drawing]!.compareTo(firstOf[b.$2.drawing]!);
    if (byDrawing != 0) return byDrawing;
    final byPlate = (a.$2.isPlate ? 0 : 1).compareTo(b.$2.isPlate ? 0 : 1);
    return byPlate != 0 ? byPlate : a.$1.compareTo(b.$1);
  });
  return [for (final (_, f) in indexed) f];
}
