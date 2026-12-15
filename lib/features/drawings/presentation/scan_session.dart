// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/drawing.dart';
import '../domain/drawing_library.dart';
import '../domain/paper_corners.dart';
import '../domain/scan_ports.dart';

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
/// stored; every photo is discarded once its step is done (saved, skipped, unreadable) and, when
/// the session ends early ([cancel] or [dispose]), every photo not yet done. The screen renders
/// the state and forwards taps; images are never logged.
class ScanSession extends ChangeNotifier {
  ScanSession({
    required PhotoSource source,
    required PaperScanner scanner,
    required DrawingLibrary library,
  })  : _source = source,
        _scanner = scanner,
        _library = library;

  final PhotoSource _source;
  final PaperScanner _scanner;
  final DrawingLibrary _library;

  ScanPhase _phase = ScanPhase.pick;
  ScanPhase get phase => _phase;

  List<PickedPhoto> _queue = const [];
  int _index = 0;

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
    _unreadable = false;
    await _analyseCurrent();
  }

  /// Reads the current photo and finds its paper, or ends the round after the last one. A photo
  /// that can't be read or analysed is discarded and noted; the next one follows.
  Future<void> _analyseCurrent() async {
    while (!_closed) {
      if (_index >= _queue.length) {
        _photo = null;
        _detection = null;
        _corners = null;
        _set(ScanPhase.done);
        return;
      }
      _set(ScanPhase.finding);
      final photo = _queue[_index];
      try {
        final bytes = await photo.readBytes();
        final detection = await _scanner.findPaper(bytes);
        // Closed meanwhile: [cancel] discarded the photo.
        if (_closed) return;
        _photo = bytes;
        _detection = detection;
        _corners = detection.corners;
        _set(ScanPhase.adjust);
        return;
      } on Object {
        // Unreadable or undecodable (also when the session closed and the file is gone). No
        // details are logged: they could describe the family's photo.
        _unreadable = true;
        _index++;
        await photo.discard();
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

  /// Leaves the crop step at once (so a second tap does nothing), discards the photo and goes on.
  Future<void> skip() async {
    if (_phase != ScanPhase.adjust) return;
    _set(ScanPhase.finding);
    await _next();
  }

  /// Straightens the current photo with [corners] and stores the drawing, then discards the
  /// photo and goes on. On an error the crop step comes back with the photo kept, so the family
  /// can try again or skip.
  Future<void> save() async {
    final photo = _photo, corners = _corners;
    if (_phase != ScanPhase.adjust || photo == null || corners == null) return;
    _set(ScanPhase.saving);
    try {
      final jpeg = await _scanner.straighten(photo, corners);
      // Closed meanwhile: the family left the flow, so nothing is saved.
      if (_closed) return;
      _saved.add(await _library.addDrawing(jpeg));
    } on Object {
      // Nothing is logged (no images).
      if (!_closed) _set(ScanPhase.adjust);
      return;
    }
    await _next();
  }

  Future<void> _next() async {
    final photo = _queue[_index];
    _unreadable = false;
    _index++;
    _photo = null;
    await photo.discard();
    await _analyseCurrent();
  }

  /// After a round: back to taking or picking photos; the saved drawings stay listed.
  void more() {
    if (_phase != ScanPhase.done) return;
    _unreadable = false;
    _queue = const [];
    _index = 0;
    _set(ScanPhase.pick);
  }

  /// Ends the session early: every photo not yet done is discarded, and running steps store
  /// nothing more (a drawing whose storing already began is kept). Safe to call more than once.
  Future<void> cancel() async {
    if (_closed) return;
    _closed = true;
    _photo = null;
    await _discardAll(_queue.skip(_index));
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
