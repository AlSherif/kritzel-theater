// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_library.dart';
import 'package:kritzel_theater/features/drawings/scanning/domain/straighten_photo_use_case.dart';

final _jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);
final _found = PaperCorners.inset(400, 300, inset: 0.1);
final _dragged = PaperCorners.inset(400, 300, inset: 0.2);

class _Photo implements PickedPhoto {
  _Photo([Uint8List? bytes, this.failRead = false]) : bytes = bytes ?? _jpeg;

  final Uint8List bytes;
  final bool failRead;
  int discarded = 0;

  @override
  Future<Uint8List> readBytes() async {
    if (failRead) throw StateError('gone');
    return bytes;
  }

  @override
  Future<void> discard() async => discarded++;
}

class _Scanner implements PaperScanner {
  _Scanner({this.found = true});

  final bool found;
  final straightened = <PaperCorners>[];
  bool failStraighten = false;

  @override
  Future<PaperDetection> findPaper(Uint8List photo) async {
    if (photo.isEmpty) throw ArgumentError('Not a readable image');
    return PaperDetection(
        width: 400, height: 300, corners: _found, found: found, preview: photo);
  }

  @override
  Future<Uint8List> straighten(Uint8List photo, PaperCorners corners,
      {int maxLongSide = 2048}) async {
    if (failStraighten) throw StateError('warp failed');
    straightened.add(corners);
    return Uint8List.fromList([0xFF, 0xD8, straightened.length]);
  }
}

class _Library implements DrawingLibrary {
  final added = <Uint8List>[];
  bool fail = false;

  @override
  Future<Drawing> addDrawing(Uint8List jpeg,
      {DrawingOrigin origin = const Scanned()}) async {
    if (fail) throw StateError('disk full');
    added.add(jpeg);
    return Drawing(
        id: DrawingId('d${added.length}'),
        createdAt: DateTime.utc(2026, 12, 20),
        widthPx: 400,
        heightPx: 300);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Scanner scanner;
  late _Library library;
  StraightenPhoto useCase() =>
      StraightenPhoto(scanner: scanner, library: library);

  setUp(() {
    scanner = _Scanner();
    library = _Library();
  });

  test('a found sheet is straightened, stored and the photo discarded',
      () async {
    final photo = _Photo();
    final outcome = await useCase()(photo);
    expect(outcome, isA<Straightened>());
    expect((outcome! as Straightened).drawing.id, DrawingId('d1'));
    expect(scanner.straightened, [_found]);
    expect(library.added, hasLength(1));
    expect(photo.discarded, 1);
  });

  test('given corners are used without looking for the sheet', () async {
    scanner = _Scanner(found: false);
    final photo = _Photo();
    final outcome = await useCase()(photo, corners: _dragged);
    expect(outcome, isA<Straightened>());
    expect(scanner.straightened, [_dragged]);
    expect(photo.discarded, 1);
  });

  test('no sheet found and no corners: nothing stored, the detection returned',
      () async {
    scanner = _Scanner(found: false);
    final photo = _Photo();
    final outcome = await useCase()(photo);
    expect(outcome, isA<PaperNotFound>());
    expect((outcome! as PaperNotFound).detection.corners, _found);
    expect(library.added, isEmpty);
    expect(photo.discarded, 1);
  });

  test('an unreadable photo, a failed warp or store: PhotoUnreadable',
      () async {
    final unreadable = _Photo(null, true);
    expect(await useCase()(unreadable), isA<PhotoUnreadable>());
    expect(unreadable.discarded, 1);

    final empty = _Photo(Uint8List(0));
    expect(await useCase()(empty), isA<PhotoUnreadable>());
    expect(empty.discarded, 1);

    scanner.failStraighten = true;
    expect(await useCase()(_Photo()), isA<PhotoUnreadable>());
    scanner.failStraighten = false;

    library.fail = true;
    final photo = _Photo();
    expect(await useCase()(photo), isA<PhotoUnreadable>());
    expect(photo.discarded, 1);
    expect(library.added, isEmpty);
  });

  test('cancelled: nothing is stored, the photo is discarded', () async {
    final photo = _Photo();
    expect(await useCase()(photo, cancelled: () => true), isNull);
    expect(library.added, isEmpty);
    expect(photo.discarded, 1);
  });

  test('store: cancelled after the warp stores nothing', () async {
    var left = false;
    final drawing = await useCase().store(_jpeg, _found, cancelled: () {
      left = true;
      return left;
    });
    expect(drawing, isNull);
    expect(scanner.straightened, [_found]);
    expect(library.added, isEmpty);
  });
}
