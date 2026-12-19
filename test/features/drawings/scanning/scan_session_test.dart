// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_library.dart';
import 'package:kritzel_theater/features/drawings/scanning/presentation/scan_session.dart';

final _jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);

class _Photo implements PickedPhoto {
  _Photo([Uint8List? bytes]) : bytes = bytes ?? _jpeg;

  final Uint8List bytes;
  int discarded = 0;

  @override
  Future<Uint8List> readBytes() async {
    if (discarded > 0) throw StateError('already discarded');
    return bytes;
  }

  @override
  Future<void> discard() async => discarded++;
}

/// A photo whose reading waits for [gate].
class _SlowPhoto extends _Photo {
  _SlowPhoto([super.bytes]);

  final gate = Completer<void>();

  @override
  Future<Uint8List> readBytes() async {
    await gate.future;
    return super.readBytes();
  }
}

class _Source implements PhotoSource {
  _Source(this.photos);

  final List<_Photo> photos;
  int? requestedLimit;

  @override
  Future<PickedPhoto?> takePhoto() async =>
      photos.isEmpty ? null : photos.first;

  @override
  Future<List<PickedPhoto>> pickPhotos(
      {int limit = maxPhotosPerSession}) async {
    requestedLimit = limit;
    return photos;
  }
}

class _GatedSource extends _Source {
  _GatedSource(super.photos);

  final gate = Completer<void>();
  int calls = 0;

  @override
  Future<PickedPhoto?> takePhoto() async {
    calls++;
    await gate.future;
    return super.takePhoto();
  }

  @override
  Future<List<PickedPhoto>> pickPhotos(
      {int limit = maxPhotosPerSession}) async {
    calls++;
    await gate.future;
    return super.pickPhotos(limit: limit);
  }
}

final _found = PaperCorners.inset(400, 300, inset: 0.1);

class _Scanner implements PaperScanner {
  final straightened = <PaperCorners>[];

  /// When set, the next straightening waits for it.
  Completer<void>? gate;
  bool failStraighten = false;

  @override
  Future<PaperDetection> findPaper(Uint8List photo) async {
    if (photo.isEmpty) throw ArgumentError('Not a readable image');
    return PaperDetection(
        width: 400, height: 300, corners: _found, found: true, preview: photo);
  }

  @override
  Future<Uint8List> straighten(Uint8List photo, PaperCorners corners,
      {int maxLongSide = 2048}) async {
    await gate?.future;
    if (failStraighten) throw StateError('warp failed');
    straightened.add(corners);
    return Uint8List.fromList([0xFF, 0xD8, straightened.length]);
  }
}

class _Library implements DrawingLibrary {
  final added = <Uint8List>[];
  final deleted = <DrawingId>[];
  bool fail = false;

  @override
  Future<void> deleteDrawing(DrawingId id) async => deleted.add(id);

  @override
  Future<Drawing> addDrawing(Uint8List jpeg,
      {DrawingOrigin origin = const Scanned()}) async {
    if (fail) throw StateError('disk full');
    added.add(jpeg);
    return Drawing(
        id: DrawingId('d${added.length}'),
        createdAt: DateTime.utc(2026, 12, 15),
        widthPx: 400,
        heightPx: 300);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Scanner scanner;
  late _Library library;

  ScanSession session(List<_Photo> photos) {
    final s = ScanSession(
        source: _Source(photos), scanner: scanner, library: library);
    addTearDown(s.dispose);
    return s;
  }

  setUp(() {
    scanner = _Scanner();
    library = _Library();
  });

  test('save and skip go on in order; the photos are kept until the round ends',
      () async {
    final photos = [_Photo(), _Photo(), _Photo()];
    final s = session(photos);
    await s.pickPhotos();
    expect(s.phase, ScanPhase.adjust);
    expect((s.index, s.count), (0, 3));
    expect(s.corners, _found);

    await s.save();
    expect(s.index, 1);
    await s.skip();
    expect([for (final p in photos) p.discarded], [0, 0, 0],
        reason: 'kept for back');
    await s.save();
    expect([for (final p in photos) p.discarded], [1, 1, 1]);

    expect(s.phase, ScanPhase.done);
    expect([for (final d in s.saved) d.id.value], ['d1', 'd2']);
    expect(library.added.map((b) => b.last), [1, 2]);
    expect(scanner.straightened, hasLength(2));
  });

  test('the camera path saves one drawing', () async {
    final photo = _Photo();
    final s = session([photo]);
    await s.takePhoto();
    await s.save();
    expect(s.phase, ScanPhase.done);
    expect(s.saved, hasLength(1));
    expect(photo.discarded, 1);
  });

  test('turning, moving and resetting set the corners straightened with',
      () async {
    final s = session([_Photo(), _Photo()]);
    await s.pickPhotos();
    s.rotate();
    expect(s.corners, _found.rotatedCounterClockwise());
    s.resetCorners();
    expect(s.corners, _found);
    final moved = PaperCorners.inset(400, 300, inset: 0.2);
    s.moveCorners(moved);
    await s.save();
    // The next photo starts with its own found corners.
    expect(s.corners, _found);
    s.rotate();
    await s.save();
    expect(scanner.straightened, [moved, _found.rotatedCounterClockwise()]);
  });

  test('an unreadable photo is discarded, noted and the next one follows',
      () async {
    final broken = _Photo(Uint8List(0)), good = _Photo();
    final s = session([broken, good]);
    await s.pickPhotos();
    expect(broken.discarded, 1);
    expect(s.phase, ScanPhase.adjust);
    expect(s.index, 1);
    expect(s.unreadable, isTrue);

    await s.skip();
    expect(s.unreadable, isFalse);
    expect(good.discarded, 1);
    expect(s.phase, ScanPhase.done);
    expect(s.saved, isEmpty);
  });

  test('a last unreadable photo ends the round with the note', () async {
    final broken = _Photo(Uint8List(0));
    final s = session([broken]);
    await s.pickPhotos();
    expect(s.phase, ScanPhase.done);
    expect(s.unreadable, isTrue);
    expect(broken.discarded, 1);
  });

  test('a failed save keeps the photo in its crop step', () async {
    final photo = _Photo();
    final s = session([photo]);
    await s.pickPhotos();
    library.fail = true;
    await s.save();
    expect(s.phase, ScanPhase.adjust);
    expect(photo.discarded, 0);
    expect(s.saved, isEmpty);

    scanner.failStraighten = true;
    library.fail = false;
    await s.save();
    expect(s.phase, ScanPhase.adjust);
    expect(photo.discarded, 0);

    // Trying again works.
    scanner.failStraighten = false;
    await s.save();
    expect(s.phase, ScanPhase.done);
    expect(s.saved, hasLength(1));
    expect(photo.discarded, 1);
  });

  test('cancel mid-queue discards every photo not yet done', () async {
    final photos = [_Photo(), _Photo(), _Photo()];
    final s = session(photos);
    await s.pickPhotos();
    await s.save();
    await s.cancel();
    expect([for (final p in photos) p.discarded], [1, 1, 1]);
    // A finished session takes no more taps.
    await s.save();
    expect(library.added, hasLength(1));
  });

  test('disposing the session discards the photos not yet done', () async {
    final photos = [_Photo(), _Photo()];
    final s = ScanSession(
        source: _Source(photos), scanner: scanner, library: library);
    await s.pickPhotos();
    s.dispose();
    await pumpEventQueue();
    expect([for (final p in photos) p.discarded], [1, 1]);
  });

  test('closing while straightening stores nothing', () async {
    final photo = _Photo();
    final s = session([photo]);
    await s.pickPhotos();
    scanner.gate = Completer<void>();
    final saving = s.save();
    expect(s.phase, ScanPhase.saving);
    await s.cancel();
    expect(photo.discarded, 1);
    scanner.gate!.complete();
    await saving;
    expect(library.added, isEmpty);
    expect(s.saved, isEmpty);
  });

  test('a second tap on skip or save while one runs does nothing', () async {
    final photos = [_Photo(), _Photo(), _Photo()];
    final s = session(photos);
    await s.pickPhotos();
    scanner.gate = Completer<void>();
    final first = s.save();
    final second = s.save();
    final skipped = s.skip();
    scanner.gate!.complete();
    await Future.wait([first, second, skipped]);
    expect(library.added, hasLength(1));
    expect(s.index, 1);
    expect([for (final p in photos) p.discarded], [0, 0, 0]);
  });

  test('a second tap while the picker is open does nothing', () async {
    final source = _GatedSource([_Photo()]);
    final s = ScanSession(source: source, scanner: scanner, library: library);
    addTearDown(s.dispose);
    final first = s.pickPhotos();
    final second = s.pickPhotos();
    final camera = s.takePhoto();
    source.gate.complete();
    await Future.wait([first, second, camera]);
    expect(source.calls, 1);
    expect(s.phase, ScanPhase.adjust);
    expect(source.photos.single.discarded, 0);
  });

  test('photos beyond the session limit are discarded at once', () async {
    final photos = [for (var i = 0; i < maxPhotosPerSession + 2; i++) _Photo()];
    final source = _Source(photos);
    final s = ScanSession(source: source, scanner: scanner, library: library);
    addTearDown(s.dispose);
    await s.pickPhotos();
    expect(source.requestedLimit, maxPhotosPerSession);
    expect(s.count, maxPhotosPerSession);
    expect([for (final p in photos.skip(maxPhotosPerSession)) p.discarded],
        [1, 1]);
    expect(photos.first.discarded, 0);
  });

  test('another round keeps the saved drawings listed', () async {
    final s = session([_Photo()]);
    await s.pickPhotos();
    await s.save();
    s.more();
    expect(s.phase, ScanPhase.pick);
    await s.start([_Photo()]);
    await s.save();
    expect(s.phase, ScanPhase.done);
    expect([for (final d in s.saved) d.id.value], ['d1', 'd2']);
  });

  test('photos handed to a closed session are discarded', () async {
    final s = session(const []);
    await s.cancel();
    final late = _Photo();
    await s.start([late]);
    expect(late.discarded, 1);
    expect(s.phase, ScanPhase.pick);
  });

  group('back to the previous photo (plan ai-review-fixes)', () {
    test('not on the first photo, nor once the round is done', () async {
      final s = session([_Photo(), _Photo()]);
      await s.pickPhotos();
      expect(s.canGoBack, isFalse);
      await s.back();
      expect(s.index, 0);
      await s.save();
      expect(s.canGoBack, isTrue);
      await s.save();
      expect(s.phase, ScanPhase.done);
      expect(s.canGoBack, isFalse);
    });

    test(
        'shows the previous photo with its corners as saved; the current '
        'one keeps its own', () async {
      final photos = [_Photo(), _Photo()];
      final s = session(photos);
      await s.pickPhotos();
      s.rotate();
      final turned = s.corners!;
      await s.save();
      final moved = PaperCorners.inset(400, 300, inset: 0.2);
      s.moveCorners(moved);

      await s.back();
      expect(s.phase, ScanPhase.adjust);
      expect(s.index, 0);
      expect(s.corners, turned);
      expect([for (final p in photos) p.discarded], [0, 0]);
      // Skipping keeps the drawing saved for it; the second photo comes back as left.
      await s.skip();
      expect(s.index, 1);
      expect(s.corners, moved);
      expect([for (final d in s.saved) d.id.value], ['d1']);
      expect(library.deleted, isEmpty);
    });

    test('saving a photo again replaces its drawing, in its place', () async {
      final photos = [_Photo(), _Photo()];
      final s = session(photos);
      await s.pickPhotos();
      await s.save();
      await s.save();
      // Round done: start one with two photos again to go back within it.
      s.more();
      final again = [_Photo(), _Photo(), _Photo()];
      await s.start(again);
      await s.save(); // d3
      await s.save(); // d4
      await s.back();
      expect(s.index, 1);
      final moved = PaperCorners.inset(400, 300, inset: 0.15);
      s.moveCorners(moved);
      await s.save(); // d5 replaces d4
      expect(library.deleted, [const DrawingId('d4')]);
      expect([for (final d in s.saved) d.id.value], ['d1', 'd2', 'd3', 'd5']);
      expect(scanner.straightened.last, moved);
      await s.save();
      expect(s.phase, ScanPhase.done);
      expect([for (final d in s.saved) d.id.value],
          ['d1', 'd2', 'd3', 'd5', 'd6']);
      // Every photo discarded exactly once, at the end of its round.
      expect([
        for (final p in [...photos, ...again]) p.discarded
      ], [
        1,
        1,
        1,
        1,
        1
      ]);
    });

    test('unreadable photos still go at once, and back passes them', () async {
      final good = _Photo(), broken = _Photo(Uint8List(0)), last = _Photo();
      final s = session([good, broken, last]);
      await s.pickPhotos();
      await s.save();
      expect(broken.discarded, 1);
      expect(s.index, 2);
      expect(s.canGoBack, isTrue);
      await s.back();
      expect(s.index, 0);
      expect(broken.discarded, 1, reason: 'not read again');
      await s.skip();
      expect(s.index, 2, reason: 'the unreadable one is passed');
    });

    test(
        'back while the last photo is read goes to the previous photo, also '
        'when that photo turns out unreadable (plan exploration-fixes)',
        () async {
      for (final readable in [true, false]) {
        final first = _Photo();
        final slow = readable ? _SlowPhoto() : _SlowPhoto(Uint8List(0));
        final s = session([first, slow]);
        await s.pickPhotos();
        final skipping = s.skip();
        await pumpEventQueue();
        expect(s.phase, ScanPhase.finding);
        expect(s.canGoBack, isTrue);
        await s.back();
        slow.gate.complete();
        await skipping;
        expect(s.phase, ScanPhase.adjust, reason: 'readable: $readable');
        expect(s.index, 0);
        expect(first.discarded, 0, reason: 'the round goes on');
        expect(slow.discarded, readable ? 0 : 1);
      }
    });

    test('ending early discards every photo of the round once', () async {
      final photos = [_Photo(), _Photo(), _Photo()];
      final s = session(photos);
      await s.pickPhotos();
      await s.save();
      await s.skip();
      await s.back();
      await s.cancel();
      await s.cancel();
      expect([for (final p in photos) p.discarded], [1, 1, 1]);
    });
  });
}
