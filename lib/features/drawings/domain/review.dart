// SPDX-License-Identifier: AGPL-3.0-or-later

import 'figure.dart';
import 'figure_orientation.dart';
import 'ids.dart';
import 'mask.dart';
import 'mask_ops.dart';

/// Long side of the review's working resolution: masks are edited at this size and scaled up to
/// the drawing's size on save.
const reviewLongSide = 1024;

/// Undo keeps at least this many steps.
const reviewUndoSteps = 50;

/// A part erased or lassoed away from a figure is kept as a figure of its own from this share
/// of the working image's area on (the segmenter's minimum component share); smaller parts are
/// specks and dropped.
const minKeptPartShare = 0.002;

/// Offline pre-sort thresholds (shares of the drawing).
abstract final class PresortRules {
  /// Taller than this → background element.
  static const sceneryHeight = 0.6;

  /// Wider than this → background element.
  static const sceneryWidth = 0.7;

  /// Touching the bottom edge (within [bottomTolerance] of the height) and at least this wide →
  /// background element (ground, a hill).
  static const groundWidth = 1 / 3;
  static const bottomTolerance = 0.01;

  /// Smaller in area than this → prop.
  static const propArea = 0.02;
}

/// The offline guess of a figure's role from its size and position in a [drawingWidth] ×
/// [drawingHeight] drawing (any scale): big, wide or ground-like → background element, small →
/// prop, else actor. Marked "guessed" until the family touches it; AI suggestions replace it
/// in M3.
SuggestedRole suggestRole({
  required PixelBox box,
  required int area,
  required int drawingWidth,
  required int drawingHeight,
}) {
  final touchesBottom =
      box.y + box.height >= drawingHeight * (1 - PresortRules.bottomTolerance);
  if (box.height > drawingHeight * PresortRules.sceneryHeight ||
      box.width > drawingWidth * PresortRules.sceneryWidth ||
      (touchesBottom && box.width >= drawingWidth * PresortRules.groundWidth)) {
    return SuggestedRole.scenery;
  }
  if (area < drawingWidth * drawingHeight * PresortRules.propArea) {
    return SuggestedRole.prop;
  }
  return SuggestedRole.actor;
}

/// One figure in the review: its mask over the whole drawing at working resolution and its
/// role. Immutable; every edit makes a new one.
final class ReviewFigure {
  ReviewFigure({
    required this.key,
    this.savedId,
    required this.mask,
    required this.role,
    this.roleGuessed = false,
    this.speaksChoice = true,
    this.name = '',
    this.orientation = FigureOrientation.sideRight,
    this.fromSplit = false,
  });

  /// A new figure with the pre-sorted role ([suggestRole], marked guessed: [roleGuessed]).
  factory ReviewFigure.suggested(int key, Mask mask, {bool fromSplit = false}) {
    final box = mask.bounds;
    final role = box == null
        ? SuggestedRole.actor
        : suggestRole(
            box: box,
            area: mask.area,
            drawingWidth: mask.width,
            drawingHeight: mask.height);
    return ReviewFigure(
        key: key,
        mask: mask,
        role: role,
        roleGuessed: true,
        fromSplit: fromSplit);
  }

  /// Unique within a review session (masks change, the key stays).
  final int key;

  /// The library figure it was loaded from (kept on save), or null for a new one.
  final FigureId? savedId;

  final Mask mask;

  /// [mask]'s area, computed once (taps and sorting use it often).
  late final int area = mask.area;

  /// The suggested role; a story may still use the figure differently (ADR-0011).
  final SuggestedRole role;

  /// Whether [role] is still the offline guess (the family hasn't chosen yet): marked
  /// "guessed" in the review and listed in the role check before saving.
  final bool roleGuessed;

  /// The family's choice whether it speaks; it only counts for actors ([speaks]).
  final bool speaksChoice;

  /// As typed; normalized ([normalizeName]) on save.
  final String name;

  /// How it is drawn (ADR-0012).
  final FigureOrientation orientation;

  /// Whether it came from an automatic split and wasn't edited since ("check the cut").
  final bool fromSplit;

  /// Whether it is suggested to speak, by the domain rule (actors only).
  bool get speaks => normalizeSpeaks(role, speaksChoice);

  ReviewFigure copyWith({
    Mask? mask,
    SuggestedRole? role,
    bool? roleGuessed,
    bool? speaksChoice,
    String? name,
    FigureOrientation? orientation,
    bool? fromSplit,
  }) =>
      ReviewFigure(
        key: key,
        savedId: savedId,
        mask: mask ?? this.mask,
        role: role ?? this.role,
        roleGuessed: roleGuessed ?? this.roleGuessed,
        speaksChoice: speaksChoice ?? this.speaksChoice,
        name: name ?? this.name,
        orientation: orientation ?? this.orientation,
        fromSplit: fromSplit ?? this.fromSplit,
      );
}

/// A list of states with undo and redo; keeps the newest [limit] steps.
final class ReviewHistory<T> {
  ReviewHistory(T initial, {this.limit = reviewUndoSteps})
      : _states = [initial];

  final int limit;
  final List<T> _states;
  int _index = 0;

  T get current => _states[_index];
  bool get canUndo => _index > 0;
  bool get canRedo => _index < _states.length - 1;

  /// Adds [state] after the current one; drops the redo steps and the oldest beyond [limit].
  void push(T state) {
    _states.removeRange(_index + 1, _states.length);
    _states.add(state);
    if (_states.length > limit + 1) _states.removeAt(0);
    _index = _states.length - 1;
  }

  /// Replaces the current state (to fold a run of small edits into one step).
  void replace(T state) {
    _states[_index] = state;
    _states.removeRange(_index + 1, _states.length);
  }

  void undo() {
    if (canUndo) _index--;
  }

  void redo() {
    if (canRedo) _index++;
  }
}

/// Why an edit did nothing (the review shows a hint).
enum ReviewMiss {
  /// The tool needs exactly one selected figure.
  selectOne,

  /// Merging needs two or more selected figures.
  selectTwo,

  /// The cut line doesn't divide a figure.
  cutMissed,

  /// "Tap figures": no figure holds two or more seeds, so nothing is separated.
  seedsMissed,

  /// The edit left the mask as it was, or would leave it empty.
  noChange,
}

/// The review of one drawing's figures: the editing rules (merge, cut, brush, lasso, delete,
/// roles) with undo and redo. Pure Dart; the screen's controller adds loading, GrabCut and save.
///
/// The selection is not part of the history; after an undo it keeps only figures that exist.
final class ReviewSession {
  ReviewSession(List<ReviewFigure> figures)
      : _history = ReviewHistory(List.unmodifiable(_largestFirst(figures))),
        _nextKey = figures.fold(0, (k, f) => f.key >= k ? f.key + 1 : k) {
    _saved = _history.current;
  }

  /// Figures from the segmenter's [candidates] (in a [drawingWidth] × [drawingHeight] drawing),
  /// placed at the working size [width] × [height] and pre-sorted.
  factory ReviewSession.fromCandidates(
    List<Candidate> candidates, {
    required int drawingWidth,
    required int drawingHeight,
    required int width,
    required int height,
  }) =>
      ReviewSession(figuresFromCandidates(candidates,
          drawingWidth: drawingWidth,
          drawingHeight: drawingHeight,
          width: width,
          height: height));

  final ReviewHistory<List<ReviewFigure>> _history;
  int _nextKey;
  Set<int> _selected = {};

  /// The figures as loaded or last saved ([markSaved]); compared by identity, so undoing back
  /// to them makes the session clean again.
  late List<ReviewFigure> _saved;

  int _keptParts = 0;

  /// The figure whose name was edited last, so a run of typing is one undo step.
  int? _namingKey;

  /// Largest first (smaller figures are drawn on top and win taps).
  List<ReviewFigure> get figures => _history.current;

  Set<int> get selected => Set.unmodifiable(_selected);

  bool get canUndo => _history.canUndo;
  bool get canRedo => _history.canRedo;

  /// Whether the figures differ from the state at load or at the last [markSaved] (the history
  /// step differs; leaving asks first).
  bool get isDirty => !identical(_history.current, _saved);

  /// Marks the current figures as saved.
  void markSaved() => _saved = _history.current;

  /// How many removed parts the last edit kept as new figures (erase or lasso −; 0 for any
  /// other edit).
  int get keptParts => _keptParts;

  ReviewFigure? figure(int key) {
    for (final f in figures) {
      if (f.key == key) return f;
    }
    return null;
  }

  /// Whether some figure's role is still only the offline guess ([ReviewFigure.roleGuessed]):
  /// saving first shows the role check.
  bool get hasGuessedRoles => figures.any((f) => f.roleGuessed);

  /// The single selected figure, or null if none or several are selected.
  ReviewFigure? get selectedFigure =>
      _selected.length == 1 ? figure(_selected.single) : null;

  /// The figure under pixel ([x], [y]): the smallest one there, or null.
  ReviewFigure? figureAt(int x, int y) {
    ReviewFigure? best;
    var bestArea = 0;
    for (final f in figures) {
      if (!f.mask.isSet(x, y)) continue;
      final area = f.area;
      if (best == null || area < bestArea) {
        best = f;
        bestArea = area;
      }
    }
    return best;
  }

  /// Selects or deselects [key].
  void toggle(int key) {
    if (figure(key) == null) return;
    _selected = {..._selected};
    if (!_selected.remove(key)) _selected.add(key);
  }

  /// Selects only [key] (null: nothing).
  void selectOnly(int? key) {
    _selected = key == null || figure(key) == null ? {} : {key};
  }

  void _commit(List<ReviewFigure> figures) {
    _history.push(List.unmodifiable(_largestFirst(figures)));
    _namingKey = null;
    _keptParts = 0;
    _keepSelection();
  }

  void _keepSelection() {
    _selected = {
      for (final key in _selected)
        if (figure(key) != null) key
    };
  }

  /// Merges the selected figures (two or more) into one: the largest keeps its role and
  /// library id; the others are gone.
  ReviewMiss? merge() {
    if (_selected.length < 2) return ReviewMiss.selectTwo;
    final chosen = [
      for (final f in figures)
        if (_selected.contains(f.key)) f
    ];
    final keeper = chosen.first; // largest first
    var mask = keeper.mask;
    for (final f in chosen.skip(1)) {
      mask = mask.union(f.mask);
    }
    _commit([
      for (final f in figures)
        if (f.key == keeper.key)
          f.copyWith(mask: mask, fromSplit: false)
        else if (!_selected.contains(f.key))
          f,
    ]);
    _selected = {keeper.key};
    return null;
  }

  /// Cuts a figure along [line] ([MaskOps.cutAlong]): the selected one, or with no single
  /// selection the one the line covers most. The largest part keeps the figure's role and
  /// library id; the others are new figures with the same role. Selects the parts.
  ReviewMiss? cut(List<MaskPoint> line) {
    final target = selectedFigure ?? _figureUnder(line);
    if (target == null) return ReviewMiss.cutMissed;
    final parts = target.mask.cutAlong(line);
    if (parts == null) return ReviewMiss.cutMissed;
    _selected = _replaceWithParts({target.key: parts});
    return null;
  }

  /// "Tap figures": the seeds per figure key, for every figure holding at least [minSeeds].
  /// A seed belongs to the figure a tap there selects ([figureAt]); one on paper within
  /// [snapRadius] (working pixels, a finger's reach) of a figure goes to the nearest figure
  /// pixel. Seeds on paper are left out. A seed alone in its figure counts too: it separates
  /// the tapped part from the rest (`FigureCutter.separate`).
  Map<int, List<MaskPoint>> seedsToSeparate(List<MaskPoint> seeds,
      {double snapRadius = 0, int minSeeds = 1}) {
    final byFigure = <int, List<MaskPoint>>{};
    for (final seed in seeds) {
      final snapped = _snapToFigure(seed, snapRadius);
      if (snapped == null) continue;
      final (figure, point) = snapped;
      byFigure.putIfAbsent(figure.key, () => []).add(point);
    }
    return {
      for (final MapEntry(:key, :value) in byFigure.entries)
        if (value.length >= minSeeds) key: value,
    };
  }

  /// The figure under [seed], or else the nearest figure pixel within [radius], with the point.
  (ReviewFigure, MaskPoint)? _snapToFigure(MaskPoint seed, double radius) {
    if (figures.isEmpty) return null;
    final x = seed.x.floor(), y = seed.y.floor();
    final width = figures.first.mask.width, height = figures.first.mask.height;
    bool inside(int px, int py) =>
        px >= 0 && py >= 0 && px < width && py < height;
    if (inside(x, y)) {
      if (figureAt(x, y) case final f?) return (f, seed);
    }
    final r = radius.floor();
    (ReviewFigure, MaskPoint)? best;
    var bestDistance = radius * radius;
    for (var py = y - r; py <= y + r; py++) {
      for (var px = x - r; px <= x + r; px++) {
        if (!inside(px, py)) continue;
        final d = ((px - x) * (px - x) + (py - y) * (py - y)).toDouble();
        if (d > bestDistance) continue;
        if (figureAt(px, py) case final f?) {
          best = (f, (x: px + 0.5, y: py + 0.5));
          bestDistance = d;
        }
      }
    }
    return best;
  }

  /// Replaces each figure in [parts] (by key) with its parts (from `FigureCutter.separate`),
  /// like a cut: the largest part keeps the figure's role and library id, the others are new
  /// figures with the same role. One undo step; selects the parts. [ReviewMiss.seedsMissed] if
  /// no figure is divided.
  ReviewMiss? separate(Map<int, List<Mask>> parts) {
    final divided = {
      for (final MapEntry(:key, :value) in parts.entries)
        if (value.length >= 2 && figure(key) != null)
          key: [...value]..sort((a, b) => b.area.compareTo(a.area)),
    };
    if (divided.isEmpty) return ReviewMiss.seedsMissed;
    _selected = _replaceWithParts(divided);
    return null;
  }

  /// Commits [parts] (largest first per figure key) in place of their figures; returns the keys
  /// of all parts.
  Set<int> _replaceWithParts(Map<int, List<Mask>> parts) {
    final added = <ReviewFigure>[];
    final keys = <int>{};
    for (final MapEntry(key: key, value: masks) in parts.entries) {
      final target = figure(key)!;
      keys.add(key);
      for (final part in masks.skip(1)) {
        final f = ReviewFigure(
          key: _nextKey++,
          mask: part,
          role: target.role,
          roleGuessed: target.roleGuessed,
          speaksChoice: target.speaksChoice,
          orientation: target.orientation,
        );
        added.add(f);
        keys.add(f.key);
      }
    }
    _commit([
      for (final f in figures)
        if (parts[f.key] case final masks?)
          f.copyWith(mask: masks.first, fromSplit: false)
        else
          f,
      ...added,
    ]);
    return keys;
  }

  ReviewFigure? _figureUnder(List<MaskPoint> line) {
    if (figures.isEmpty || line.isEmpty) return null;
    final width = figures.first.mask.width, height = figures.first.mask.height;
    final stroke = strokeMask(width, height, line, cutHalfWidth);
    ReviewFigure? best;
    var bestOverlap = 0;
    for (final f in figures) {
      final overlap = f.mask.overlap(stroke);
      if (overlap > bestOverlap) {
        best = f;
        bestOverlap = overlap;
      }
    }
    return best;
  }

  /// Paints ([add]) or erases along [line] with [radius] on the selected figure. Erased parts
  /// are kept as figures ([_takeAway]); erasing a figure away deletes it.
  ReviewMiss? brush(List<MaskPoint> line, double radius, {required bool add}) {
    final target = selectedFigure;
    if (target == null) return ReviewMiss.selectOne;
    final stroke =
        strokeMask(target.mask.width, target.mask.height, line, radius);
    return add
        ? _edit(target, target.mask.union(stroke))
        : _takeAway(target, target.mask.subtract(stroke));
  }

  /// Adds ([add]) or takes away the area inside [polygon] on the selected figure. Parts taken
  /// away are kept as figures ([_takeAway]).
  ReviewMiss? lasso(List<MaskPoint> polygon, {required bool add}) {
    final target = selectedFigure;
    if (target == null) return ReviewMiss.selectOne;
    final area = polygonMask(target.mask.width, target.mask.height, polygon);
    return add
        ? _edit(target, target.mask.union(area))
        : _takeAway(target, target.mask.subtract(area));
  }

  /// Shrinks [target] to [mask]: the removed pixels' connected parts of at least
  /// [minKeptPartShare] of the image become new pre-sorted figures (smaller ones are dropped),
  /// in the same undo step; [target] stays selected. A [mask] that is empty deletes [target]
  /// and keeps nothing.
  ReviewMiss? _takeAway(ReviewFigure target, Mask mask) {
    if (mask.isEmpty || mask.samePixels(target.mask)) {
      return _edit(target, mask);
    }
    final old = target.mask;
    final minArea = (old.width * old.height * minKeptPartShare).ceil();
    final kept = [
      for (final part in old.subtract(mask).components(minArea: minArea))
        ReviewFigure.suggested(_nextKey++, part),
    ];
    _commit([
      for (final f in figures)
        f.key == target.key ? f.copyWith(mask: mask, fromSplit: false) : f,
      ...kept,
    ]);
    _keptParts = kept.length;
    return null;
  }

  /// A new figure from the area inside [polygon] (in a [width] × [height] working image),
  /// pre-sorted and selected.
  ReviewMiss? lassoNew(List<MaskPoint> polygon,
      {required int width, required int height}) {
    final mask = polygonMask(width, height, polygon);
    if (mask.isEmpty) return ReviewMiss.noChange;
    final added = ReviewFigure.suggested(_nextKey++, mask);
    _commit([...figures, added]);
    _selected = {added.key};
    return null;
  }

  /// "Copy in" ("Cut more from this image"): a new figure with the mask, role, name and
  /// orientation of [reference] (an existing figure shown outside the session), not linked to
  /// it ([ReviewFigure.savedId] is null), so it can be merged with other parts; selected. The
  /// reference itself is never changed.
  ReviewMiss? copyIn(ReviewFigure reference) {
    if (reference.mask.isEmpty) return ReviewMiss.noChange;
    final added = ReviewFigure(
      key: _nextKey++,
      mask: reference.mask,
      role: reference.role,
      speaksChoice: reference.speaksChoice,
      name: reference.name,
      orientation: reference.orientation,
    );
    _commit([...figures, added]);
    _selected = {added.key};
    return null;
  }

  /// Replaces the selected figure's mask (e.g. after "refine edge").
  ReviewMiss? replaceMask(int key, Mask mask) {
    final target = figure(key);
    if (target == null) return ReviewMiss.selectOne;
    if (mask.isEmpty) return ReviewMiss.noChange;
    return _edit(target, mask);
  }

  ReviewMiss? _edit(ReviewFigure target, Mask mask) {
    if (mask.samePixels(target.mask)) return ReviewMiss.noChange;
    if (mask.isEmpty) {
      _commit([
        for (final f in figures)
          if (f.key != target.key) f
      ]);
      return null;
    }
    _commit([
      for (final f in figures)
        f.key == target.key ? f.copyWith(mask: mask, fromSplit: false) : f,
    ]);
    return null;
  }

  /// Removes the selected figures from the review (the library changes only on save).
  ReviewMiss? delete() {
    if (_selected.isEmpty) return ReviewMiss.selectOne;
    _commit([
      for (final f in figures)
        if (!_selected.contains(f.key)) f
    ]);
    return null;
  }

  /// Replaces every figure (e.g. "find figures again"); one undo step.
  void replaceAll(List<ReviewFigure> figures) {
    _nextKey = figures.fold(_nextKey, (k, f) => f.key >= k ? f.key + 1 : k);
    _commit(figures);
    _selected = {};
  }

  /// The next free figure key (for figures made outside the session).
  int takeKey() => _nextKey++;

  // Roles.

  void setRole(int key, SuggestedRole role) =>
      _role(key, (f) => f.copyWith(role: role, roleGuessed: false));

  void setSpeaks(int key, bool speaks) =>
      _role(key, (f) => f.copyWith(speaksChoice: speaks, roleGuessed: false));

  void setOrientation(int key, FigureOrientation orientation) =>
      _role(key, (f) => f.copyWith(orientation: orientation));

  /// Sets the name as typed; consecutive edits of one figure's name are one undo step.
  void setName(int key, String name) {
    final target = figure(key);
    if (target == null || target.name == name) return;
    final updated = [
      for (final f in figures) f.key == key ? f.copyWith(name: name) : f,
    ];
    if (_namingKey == key) {
      _history.replace(List.unmodifiable(updated));
    } else {
      _commit(updated);
    }
    _namingKey = key;
  }

  void _role(int key, ReviewFigure Function(ReviewFigure) change) {
    final target = figure(key);
    if (target == null) return;
    final changed = change(target);
    if (changed.role == target.role &&
        changed.roleGuessed == target.roleGuessed &&
        changed.speaksChoice == target.speaksChoice &&
        changed.orientation == target.orientation) {
      return; // nothing changed: no undo step, still clean
    }
    _commit([
      for (final f in figures) f.key == key ? changed : f,
    ]);
  }

  void undo() {
    _history.undo();
    _namingKey = null;
    _keptParts = 0;
    _keepSelection();
  }

  void redo() {
    _history.redo();
    _namingKey = null;
    _keptParts = 0;
    _keepSelection();
  }
}

List<ReviewFigure> _largestFirst(List<ReviewFigure> figures) =>
    [...figures]..sort((a, b) => b.area.compareTo(a.area));

/// Two masks count as the same figure from this overlap (intersection over union) on.
const sameFigureOverlap = 0.5;

/// [fresh] figures (e.g. found again) with the library id and role of the [previous] figure
/// each one matches (overlap ≥ [sameFigureOverlap], best matches first, each used once), so
/// finding figures again doesn't lose saved figures or chosen roles. Unmatched fresh figures
/// stay as they are.
List<ReviewFigure> carryOver(
    List<ReviewFigure> fresh, List<ReviewFigure> previous) {
  final pairs = <(double, int, int)>[];
  for (var i = 0; i < fresh.length; i++) {
    for (var j = 0; j < previous.length; j++) {
      final both = fresh[i].mask.overlap(previous[j].mask);
      if (both == 0) continue;
      final iou = both / (fresh[i].area + previous[j].area - both);
      if (iou >= sameFigureOverlap) pairs.add((iou, i, j));
    }
  }
  pairs.sort((a, b) => b.$1.compareTo(a.$1));
  final match = <int, ReviewFigure>{};
  final used = <int>{};
  for (final (_, i, j) in pairs) {
    if (match.containsKey(i) || used.contains(j)) continue;
    match[i] = previous[j];
    used.add(j);
  }
  return [
    for (var i = 0; i < fresh.length; i++)
      if (match[i] case final old?)
        ReviewFigure(
          key: fresh[i].key,
          savedId: old.savedId,
          mask: fresh[i].mask,
          role: old.role,
          roleGuessed: old.roleGuessed,
          speaksChoice: old.speaksChoice,
          name: old.name,
          orientation: old.orientation,
          fromSplit: fresh[i].fromSplit,
        )
      else
        fresh[i],
  ];
}

/// A fresh candidate counts as an existing figure from this overlap on ("Cut more from this
/// image" leaves it out).
const existingFigureOverlap = 0.8;

/// [fresh] without the figures whose mask overlaps one of the [existing] figures with
/// intersection over union ≥ [existingFigureOverlap].
List<ReviewFigure> withoutExisting(
        List<ReviewFigure> fresh, List<ReviewFigure> existing) =>
    [
      for (final f in fresh)
        if (!existing.any((e) {
          final both = f.mask.overlap(e.mask);
          return both > 0 &&
              both / (f.area + e.area - both) >= existingFigureOverlap;
        }))
          f,
    ];

/// Review figures from the segmenter's [candidates] (in a [drawingWidth] × [drawingHeight]
/// drawing), placed at the working size [width] × [height] and pre-sorted; keys from [firstKey].
List<ReviewFigure> figuresFromCandidates(
  List<Candidate> candidates, {
  required int drawingWidth,
  required int drawingHeight,
  required int width,
  required int height,
  int firstKey = 0,
}) {
  var key = firstKey;
  return [
    for (final c in candidates)
      if (placeBoxMask(c.box, c.mask,
              sourceWidth: drawingWidth,
              sourceHeight: drawingHeight,
              width: width,
              height: height)
          case final mask when !mask.isEmpty)
        ReviewFigure.suggested(key++, mask, fromSplit: c.fromSplit),
  ];
}

/// A saved [figure] (its box-sized [boxMask] in a [drawingWidth] × [drawingHeight] drawing) as
/// a review figure at the working size [width] × [height], with its stored role.
ReviewFigure reviewFigureFromSaved(
  int key,
  Figure figure,
  Mask boxMask, {
  required int drawingWidth,
  required int drawingHeight,
  required int width,
  required int height,
}) =>
    ReviewFigure(
      key: key,
      savedId: figure.id,
      mask: placeBoxMask(figure.box, boxMask,
          sourceWidth: drawingWidth,
          sourceHeight: drawingHeight,
          width: width,
          height: height),
      role: figure.role,
      speaksChoice: figure.role == SuggestedRole.actor ? figure.speaks : true,
      name: figure.name ?? '',
      orientation: figure.orientation,
    );
