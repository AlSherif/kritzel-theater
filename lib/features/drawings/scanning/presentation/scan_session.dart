// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../library/library.dart';
import '../domain/paper_corners.dart';
import '../domain/scan_ports.dart';
import '../domain/straighten_photo_use_case.dart';

/// Where a scan session stands.
enum ScanPhase {
  /// Waiting for photos: take one or pick several.
  pick,

  /// Reading the current photo and finding its paper.
  finding,

  /// The crop step of the current photo: drag the corners, turn, skip or save.
  adjust,

  /// Straightening and storing the current photo's drawing.
  saving,

  /// Every photo is done; [ScanSession.saved] lists the drawings of this session.
  done,
}

/// The rules of one scan session: the photo queue (at most [maxPhotosPerSession]), one crop step
/// per photo, and the drawings saved on the way. Only the cropped, straightened drawing is
/// stored. [back] goes from a crop step to the previous photo's (plan ai-review-fixes, Decision
/// 3): a saved or skipped photo is kept (only in the app's temporary storage) until the round
/// ends ([ScanPhase.done]) or the session ends early ([cancel] or [dispose]), then every photo
/// of the round is discarded; an unreadable photo is discarded at once. Saving a photo again
/// replaces the drawing saved for it in this session. The screen renders the state and forwards
/// taps; images are never logged.
class ScanSession extends ChangeNotifier {
  ScanSession({
    required PhotoSource source,
    required PaperScanner scanner,
    required DrawingLibrary library,
  })  : _source = source,
        _straighten = StraightenPhoto(scanner: scanner, library: library),
        _library = library;

  final PhotoSource _source;

  /// The find and store steps (the use case); the round's rules stay here.
  final StraightenPhoto _straighten;
  final DrawingLibrary _library;

  ScanPhase _phase = ScanPhase.pick;
  ScanPhase get phase => _phase;

  List<PickedPhoto> _queue = const [];
  int _index = 0;

  /// The photos of the round already discarded (unreadable ones, by their place).
  final Set<int> _discarded = {};

  /// The corners each photo of the round had when its step was left (saved, skipped or back).
  final Map<int, PaperCorners> _leftWith = {};

  /// The drawing saved for each photo of the round.
  final Map<int, Drawing> _savedFor = {};

  /// The number of photos in the current round.
  int get count => _queue.length;

  /// The current photo's place in the round, from 0.
  int get index => _index;

  Uint8List? _photo;
  PaperDetection? _detection;

  /// The paper found in the current photo; set in [ScanPhase.adjust] and [ScanPhase.saving].
  PaperDetection? get detection => _detection;

  PaperCorners? _corners;

  /// The corners the current photo will be straightened with (found, dragged or turned).
  PaperCorners? get corners => _corners;

  bool _unreadable = false;

  /// Whether the photo before the current step (or, when done, the last one) couldn't be read.
  bool get unreadable => _unreadable;

  final List<Drawing> _saved = [];

  /// The drawings saved in this session, in order.
  List<Drawing> get saved => List.unmodifiable(_saved);

  bool _closed = false;

  /// Whether the camera or the picker is open (a second tap meanwhile does nothing).
  bool _choosing = false;

  /// Takes one photo with the camera and starts a round with it.
  Future<void> takePhoto() => _choose(() async {
        final photo = await _source.takePhoto();
        return photo == null ? const [] : [photo];
      });

  /// Picks photos from the gallery and starts a round with them.
  Future<void> pickPhotos() => _choose(_source.pickPhotos);

  Future<void> _choose(Future<List<PickedPhoto>> Function() choose) async {
    if (_phase != ScanPhase.pick || _choosing) return;
    _choosing = true;
    final List<PickedPhoto> photos;
    try {
      photos = await choose();
    } finally {
      _choosing = false;
    }
    if (photos.isNotEmpty) await start(photos);
  }

  /// Starts a round with [photos]: those beyond [maxPhotosPerSession] are discarded at once, and
  /// all of them if the session is closed or a round is running.
  Future<void> start(List<PickedPhoto> photos) async {
    if (_closed || _phase != ScanPhase.pick) {
      await _discardAll(photos);
      return;
    }
    await _discardAll(photos.skip(maxPhotosPerSession));
    _queue = List.unmodifiable(photos.take(maxPhotosPerSession));
    _index = 0;
    _discarded.clear();
    _leftWith.clear();
    _savedFor.clear();
    _unreadable = false;
    _backPending = false;
    await _analyseCurrent();
  }

  /// Whether [back] goes to an earlier photo's crop step: in a crop step or while the next
  /// photo is read ([ScanPhase.finding]), with a readable photo before the current one.
  bool get canGoBack =>
      (_phase == ScanPhase.adjust || _phase == ScanPhase.finding) &&
      _index < _queue.length &&
      _previous() != null;

  /// Whether the session is reading a photo or storing a drawing: back then never leaves the
  /// screen (plan exploration-fixes, U20).
  bool get busy => _phase == ScanPhase.finding || _phase == ScanPhase.saving;

  /// The photos of the round neither saved nor discarded yet: "Stop" drops them.
  int get unsavedPhotos => [
        for (var i = 0; i < _queue.length; i++)
          if (!_savedFor.containsKey(i) && !_discarded.contains(i)) i
      ].length;

  /// A [back] asked for while the current photo was being read: done once it is read.
  bool _backPending = false;

  /// The place of the readable photo before the current one, or null.
  int? _previous() {
    for (var i = _index - 1; i >= 0; i--) {
      if (!_discarded.contains(i)) return i;
    }
    return null;
  }

  /// Goes from the crop step to the previous photo's, with the corners it was left with (saved,
  /// skipped); the current photo is kept with its corners. While the next photo is read, it
  /// goes there once the reading ends (plan exploration-fixes, U20). Does nothing without
  /// [canGoBack].
  Future<void> back() async {
    if (_phase == ScanPhase.finding) {
      if (canGoBack) _backPending = true;
      return;
    }
    final previous = _previous();
    if (_phase != ScanPhase.adjust || previous == null) return;
    final corners = _corners;
    if (corners != null) _leftWith[_index] = corners;
    _unreadable = false;
    _photo = null;
    _index = previous;
    await _analyseCurrent();
  }

  /// Reads the current photo and finds its paper, or ends the round after the last one. A photo
  /// that can't be read or analysed is discarded and noted; the next one follows.
  Future<void> _analyseCurrent() async {
    while (!_closed) {
      if (_index >= _queue.length) {
        _backPending = false;
        _photo = null;
        _detection = null;
        _corners = null;
        // The round is over: no way back, every kept photo goes.
        await _discardRound();
        _set(ScanPhase.done);
        return;
      }
      _set(ScanPhase.finding);
      final photo = _queue[_index];
      try {
        final bytes = await photo.readBytes();
        final detection = await _straighten.findPaper(bytes);
        // Closed meanwhile: [cancel] discarded the photo.
        if (_closed) return;
        if (_backPending) {
          // Back was asked for while reading: on to the previous photo; this one is kept.
          _backPending = false;
          if (_previous() case final previous?) {
            _index = previous;
            continue;
          }
        }
        _photo = bytes;
        _detection = detection;
        _corners = _leftWith[_index] ?? detection.corners;
        _set(ScanPhase.adjust);
        return;
      } on Object {
        // Unreadable or undecodable (also when the session closed and the file is gone). No
        // details are logged: they could describe the family's photo.
        _unreadable = true;
        _discarded.add(_index);
        await photo.discard();
        // A back asked for while reading still goes to the previous photo (not on to the next,
        // or past the last one to the round's end).
        final previous = _backPending ? _previous() : null;
        _backPending = false;
        _index = previous ?? _index + 1;
      }
    }
  }

  /// Moves the corners of the crop step (the editor refuses a quad that folds over).
  void moveCorners(PaperCorners corners) {
    if (_phase != ScanPhase.adjust) return;
    _corners = corners;
    notifyListeners();
  }

  /// Puts the corners back where they were found.
  void resetCorners() {
    final detection = _detection;
    if (_phase != ScanPhase.adjust || detection == null) return;
    _corners = detection.corners;
    notifyListeners();
  }

  /// Turns the drawing a quarter turn (counter-clockwise corners: the result turns clockwise).
  void rotate() {
    final corners = _corners;
    if (_phase != ScanPhase.adjust || corners == null) return;
    _corners = corners.rotatedCounterClockwise();
    notifyListeners();
  }

  /// Leaves the crop step at once (so a second tap does nothing) and goes on; the photo is kept
  /// for [back], and a drawing saved for it earlier stays.
  Future<void> skip() async {
    if (_phase != ScanPhase.adjust) return;
    _set(ScanPhase.finding);
    await _next();
  }

  /// Straightens the current photo with [corners] and stores the drawing, then goes on (the
  /// photo is kept for [back]). A drawing saved for the photo earlier in this session is
  /// replaced: deleted once the new one is stored, which takes its place in [saved]. On an
  /// error the crop step comes back, so the family can try again or skip.
  Future<void> save() async {
    final photo = _photo, corners = _corners;
    if (_phase != ScanPhase.adjust || photo == null || corners == null) return;
    _set(ScanPhase.saving);
    try {
      final drawing =
          await _straighten.store(photo, corners, cancelled: () => _closed);
      // Closed meanwhile: the family left the flow, so nothing is saved.
      if (drawing == null) return;
      final earlier = _savedFor[_index];
      _savedFor[_index] = drawing;
      final at = earlier == null ? -1 : _saved.indexOf(earlier);
      if (at < 0) {
        _saved.add(drawing);
      } else {
        _saved[at] = drawing;
      }
      // It has no figures yet: the review comes after the session.
      if (earlier != null) {
        await _library.deleteDrawing(earlier.id).catchError((Object _) {});
      }
    } on Object {
      // Nothing is logged (no images).
      if (!_closed) _set(ScanPhase.adjust);
      return;
    }
    await _next();
  }

  Future<void> _next() async {
    final corners = _corners;
    if (corners != null) _leftWith[_index] = corners;
    _unreadable = false;
    _index++;
    _photo = null;
    await _analyseCurrent();
  }

  /// Discards every photo of the round not discarded yet.
  Future<void> _discardRound() async {
    final photos = [
      for (final (i, photo) in _queue.indexed)
        if (_discarded.add(i)) photo
    ];
    await _discardAll(photos);
  }

  /// After a round: back to taking or picking photos; the saved drawings stay listed.
  void more() {
    if (_phase != ScanPhase.done) return;
    _unreadable = false;
    _queue = const [];
    _index = 0;
    _discarded.clear();
    _leftWith.clear();
    _savedFor.clear();
    _backPending = false;
    _set(ScanPhase.pick);
  }

  /// Ends the session early: every photo of the round is discarded (the ones done and kept for
  /// [back] too), and running steps store nothing more (a drawing whose storing already began is
  /// kept). Safe to call more than once.
  Future<void> cancel() async {
    if (_closed) return;
    _closed = true;
    _photo = null;
    await _discardRound();
  }

  @override
  void dispose() {
    unawaited(cancel());
    super.dispose();
  }

  void _set(ScanPhase phase) {
    if (_closed) return;
    _phase = phase;
    notifyListeners();
  }

  static Future<void> _discardAll(Iterable<PickedPhoto> photos) async {
    for (final photo in photos.toList()) {
      await photo.discard();
    }
  }
}
