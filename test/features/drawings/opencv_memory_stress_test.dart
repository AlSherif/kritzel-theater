// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/data/metadata_codec.dart';
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_figure_cutter.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_metadata.dart';
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_segmenter.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../fixtures/drawings/synthetic.dart';

/// Plan native-crash: OpenCV pixel data must not be read after its Mat may have been freed.
/// A view of a temporary Mat's pixels (`cv.max(a, b).data`) keeps nothing alive; a garbage
/// collection between the view and its copy frees the Mat, and the copy reads freed memory:
/// different bytes (the "mask bytes differ" flake) or a SIGSEGV in a worker isolate (the
/// crash during scan and cut-out on the Android emulator). This test runs the OpenCV paths
/// of scan, review and cut-out many times under allocation pressure, on this isolate and in
/// parallel worker isolates (one isolate group: their garbage collections hit each other),
/// and expects every result byte-identical to a reference computed once.

/// Sheet size: half the fixture default, so the rounds stay within the runtime budget.
const _width = 700, _height = 500;

const _rounds = 50;
const _workers = 4;
const _workerRounds = 20;

/// The sheets the test runs on, sendable to worker isolates.
typedef _Input = ({String name, Uint8List jpeg, List<Mask> masks});

/// Every output of [input] as named bytes.
Map<String, Uint8List> _outputs(_Input input) {
  final out = <String, Uint8List>{};
  _churn();
  final candidates = segmentSync(input.jpeg);
  for (final (i, c) in candidates.indexed) {
    out['candidate $i'] = Uint8List.fromList([
      ...utf8.encode('${c.box} ${c.fromSplit} '),
      ...c.mask.pixels,
    ]);
  }
  _churn();
  out['prepare'] = prepareSync(input.jpeg).bytes;
  _churn();
  out['measured drawing'] =
      utf8.encode(encodeMeasuredDrawing(measureDrawingSync(input.jpeg)));
  _churn();
  final cuts = cutOutSync(input.jpeg, input.masks);
  for (final (i, cut) in cuts.indexed) {
    if (cut == null) {
      out['cut $i'] = Uint8List(0);
      continue;
    }
    out['cut $i box'] = utf8.encode('${cut.box}');
    out['cut $i sprite'] = cut.spritePng;
    out['cut $i mask'] = cut.maskPng;
    out['cut $i look'] =
        utf8.encode(cut.look == null ? 'none' : encodeMeasuredLook(cut.look!));
    _churn();
    out['cut $i readMask(sprite)'] = readMaskSync(cut.spritePng).pixels;
    out['cut $i readMask(mask)'] = readMaskSync(cut.maskPng).pixels;
  }
  _churn();
  for (final (i, mask) in input.masks.indexed) {
    out['softAlpha $i'] = softAlpha(mask);
  }
  return out;
}

/// Keeps the heap near its collection thresholds: Dart garbage and unowned native Mats, so the
/// next allocations in the code under test may run a collection and the Mats' finalizers.
void _churn() {
  final mats = [
    for (var i = 0; i < 6; i++) cv.Mat.zeros(256, 256, cv.MatType.CV_8UC3),
  ];
  final junk = [for (var i = 0; i < 48; i++) Uint8List(32 * 1024)];
  _sink += mats.length + junk.length;
}

var _sink = 0;

/// The names whose bytes differ from [reference] (missing or extra names included).
List<String> _differences(
    Map<String, Uint8List> reference, Map<String, Uint8List> actual) {
  final names = {...reference.keys, ...actual.keys};
  return [
    for (final name in names)
      if (!_same(reference[name], actual[name])) name,
  ];
}

bool _same(Uint8List? a, Uint8List? b) {
  if (a == null || b == null || a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// [rounds] runs over every input, each compared with [reference]; the differences found.
List<String> _stress(List<_Input> inputs,
    List<Map<String, Uint8List>> reference, int rounds, String who) {
  final failures = <String>[];
  for (var round = 0; round < rounds; round++) {
    for (final (i, input) in inputs.indexed) {
      final differences = _differences(reference[i], _outputs(input));
      if (differences.isNotEmpty) {
        failures.add('$who round $round ${input.name}: $differences');
      }
    }
  }
  return failures;
}

void main() {
  late List<_Input> inputs;
  late List<Map<String, Uint8List>> reference;

  setUpAll(() async {
    final sheets = [
      ...(await separateSheets(width: _width, height: _height)).take(2),
      ...await touchingSheets(count: 1, width: _width, height: _height),
    ];
    inputs = [
      for (final s in sheets)
        (
          name: s.name,
          jpeg: s.jpeg,
          masks: [for (final f in s.figures) f.mask],
        ),
    ];
    reference = [for (final input in inputs) _outputs(input)];
  });

  test(
      'the outputs are byte-identical over $_rounds rounds under allocation '
      'pressure', () {
    final failures = _stress(inputs, reference, _rounds, 'main');
    expect(failures, isEmpty);
    expect(_sink, greaterThan(0));
  }, timeout: const Timeout(Duration(minutes: 5)));

  test('the outputs are byte-identical in $_workers parallel worker isolates',
      () async {
    // Locals, so each worker's closure carries only what it needs.
    final sent = inputs, expected = reference;
    final failures = await Future.wait([
      for (var w = 0; w < _workers; w++)
        Isolate.run(() => _stress(sent, expected, _workerRounds, 'worker $w')),
    ]);
    expect(failures.expand((f) => f), isEmpty);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
