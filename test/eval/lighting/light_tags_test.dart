// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../support/test_photos.dart';
import 'light_tags.dart';

/// The light-source tags (plan lighting-spike, Decision 2), offline: the variant's request and
/// scoring, the ground truth, and the recorded answers' scores (printed as the report's table).
///
/// `KRITZEL_LIGHT_SHEETS=1` also writes, from the test photos: the ground truth drawn over
/// each straightened sheet, small, as `docs/evaluations/made-up-drawings/lighting-truth-<photo>.jpg`
/// (on the committed set; on another photos dir in `build/eval/lighting/`), and the straightened sheets with `lights.json` into
/// `build/eval/lighting/` for the developer player's lighting lab (local only).
void main() {
  test('the variant adds light and shining to every figure', () {
    final schema = lightSchema();
    final figure = ((schema['properties']! as Map)['figures'] as Map)['items']
        as Map<String, dynamic>;
    expect((figure['properties'] as Map).keys,
        containsAll(<String>['light', 'shining', 'box', 'what']));
    expect(figure['required'], containsAll(<String>['light', 'shining']));
    expect(((figure['properties'] as Map)['light'] as Map)['enum'],
        [...lightKinds, 'none']);
  });

  test('marks are read from an answer, bad boxes kept as null', () {
    final marks = parseLights({
      'figures': [
        {
          'what': 'Sonne',
          'light': 'sun',
          'shining': true,
          'box': [0.7, 0, 1, 0.4]
        },
        {
          'what': 'Mädchen',
          'light': 'none',
          'shining': false,
          'box': [0, 0, 1, 1]
        },
        {
          'what': 'Lampe',
          'light': 'lamp',
          'shining': false,
          'box': [0.5, 0.5, 0.4, 0.6]
        },
      ],
    });
    expect(marks, hasLength(2));
    expect(marks.first.kind, 'sun');
    expect(marks.first.box, isNotNull);
    expect(marks.last.box, isNull);
  });

  test('scoring: hits, wrong kinds, misses, optional marks and false alarms',
      () {
    final truth = loadLights()['boy-in-the-kitchen']!;
    MarkedLight mark(int i, String kind, List<double> b,
            {bool shining = true}) =>
        (
          index: i,
          what: kind,
          kind: kind,
          shining: shining,
          box: (x0: b[0], y0: b[1], x1: b[2], y1: b[3]),
        );
    final score = scoreLights([
      // The ceiling lamp, a tighter box (centre inside).
      mark(0, 'lamp', [0.43, 0.04, 0.52, 0.14]),
      // The candle on the cake, called a lamp.
      mark(1, 'lamp', [0.3, 0.58, 0.38, 0.65]),
      // The window: optional.
      mark(2, 'window', [0.1, 0.15, 0.3, 0.3]),
      // The boy: a false alarm.
      mark(3, 'star', [0.381, 0.439, 0.75, 0.888]),
    ], truth);
    expect(score.hits, 1);
    expect(score.shiningRight, 1);
    expect(score.wrongKind, 1);
    expect(score.misses, 0);
    expect(score.optional, 1);
    expect(score.falseAlarms, 1);
    expect(scoreLights(const [], truth).misses, 2);
  });

  test('the ground truth names every test photo, with boxes in 0..1', () {
    final lights = loadLights();
    expect(lights.keys.toSet(), loadTruth().map((t) => t.name).toSet());
    for (final photo in lights.values) {
      for (final l in [...photo.lights, ...photo.optional]) {
        expect(l.box.x0, lessThan(l.box.x1));
        expect(l.box.y0, lessThan(l.box.y1));
        expect(
            [l.box.x0, l.box.y0, l.box.x1, l.box.y1]
                .every((v) => v >= 0 && v <= 1),
            isTrue);
      }
      for (final l in photo.lights) {
        expect(lightKinds, contains(l.kind));
        expect(l.shining, isNotNull);
      }
    }
  });

  // The recorded paid runs were made on the real drawings and left the repository (plan
  // replace-real-drawings): on the committed set this prints an empty table, and the
  // scoring is checked by the hand-made cases above. A new run records into lightRawDir.
  test('the recorded answers, scored (the report\'s table)', () {
    final truth = loadLights();
    final runs = Directory(lightRawDir).existsSync()
        ? (Directory(lightRawDir)
            .listSync()
            .whereType<Directory>()
            .map((d) => d.uri.pathSegments.where((s) => s.isNotEmpty).last)
            .toList()
          ..sort())
        : <String>[];
    final out = StringBuffer(
        '| Model | Run | Hits (right kind) | Wrong kind | Missed | False alarms | Optional marked | Shining right | Answers | Cost |\n'
        '| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |\n');
    final notes = StringBuffer();
    for (final model in lightModels) {
      for (final run in runs) {
        final total = LightScore();
        var answers = 0, failed = 0;
        var cost = 0.0;
        for (final MapEntry(key: photo, value: lights) in truth.entries) {
          final recorded = recordedLights(run, model.dir, photo);
          if (recorded == null) continue;
          answers++;
          cost += recorded.cost;
          final marks = recorded.marks;
          if (marks == null) {
            failed++;
            final miss = scoreLights(const [], lights);
            total.add(miss);
            continue;
          }
          final score = scoreLights(marks, lights);
          total.add(score);
          notes
              .writeln('${model.label} $run $photo: ${score.notes.join('; ')}');
        }
        if (answers == 0) continue;
        out.writeln('| ${model.label} | $run | ${total.hits}/${total.expected} '
            '| ${total.wrongKind} | ${total.misses} | ${total.falseAlarms} '
            '| ${total.optional} | ${total.shiningRight}/${total.hits} '
            '| ${answers - failed}/$answers | \$${cost.toStringAsFixed(4)} |');
      }
    }
    // ignore: avoid_print
    print('$out\n$notes');
  });

  test('sheets and truth overlays (KRITZEL_LIGHT_SHEETS=1)', () {
    final lights = loadLights();
    const build = 'build/eval/lighting';
    Directory('$build/sheets').createSync(recursive: true);
    File('$photosDir/lights.json').copySync('$build/lights.json');
    for (final truth in loadTruth()) {
      final sheet = cv.imdecode(truth.straightened(), cv.IMREAD_COLOR);
      try {
        // The lab's sheet: long side 1600.
        final scale = 1600 / math.max(sheet.cols, sheet.rows);
        final big = cv.resize(
            sheet, ((sheet.cols * scale).round(), (sheet.rows * scale).round()),
            interpolation: cv.INTER_AREA);
        final (ok, jpg) = cv.imencode('.jpg', big,
            params: cv.VecI32.fromList([cv.IMWRITE_JPEG_QUALITY, 88]));
        expect(ok, isTrue);
        File('$build/sheets/${truth.name}.jpg').writeAsBytesSync(jpg);
        big.dispose();
        // The owner's overlay: long side 560, expected lights green, optional ones orange.
        final small = 560 / math.max(sheet.cols, sheet.rows);
        final view = cv.resize(
            sheet, ((sheet.cols * small).round(), (sheet.rows * small).round()),
            interpolation: cv.INTER_AREA);
        final w = view.cols, h = view.rows;
        cv.Rect rect(NormBox b) {
          final x0 = (b.x0 * w).round(), y0 = (b.y0 * h).round();
          return cv.Rect(x0, y0, math.max(1, (b.x1 * w).round() - x0),
              math.max(1, (b.y1 * h).round() - y0));
        }

        void label(String text, cv.Rect r, cv.Scalar colour) {
          final origin = cv.Point(
              math.min(r.x + 2, w - 120),
              r.y + r.height + 14 > h
                  ? math.max(12, r.y - 4)
                  : r.y + r.height + 14);
          cv.putText(view, text, origin, cv.FONT_HERSHEY_SIMPLEX, 0.42,
              cv.Scalar(255, 255, 255),
              thickness: 3, lineType: cv.LINE_AA);
          cv.putText(view, text, origin, cv.FONT_HERSHEY_SIMPLEX, 0.42, colour,
              thickness: 1, lineType: cv.LINE_AA);
        }

        final photo = lights[truth.name]!;
        for (final (i, o) in photo.optional.indexed) {
          final r = rect(o.box);
          cv.rectangle(view, r, cv.Scalar(0, 140, 255), thickness: 1);
          label('optional ${i + 1}', r, cv.Scalar(0, 110, 230));
        }
        for (final l in photo.lights) {
          final r = rect(l.box);
          cv.rectangle(view, r, cv.Scalar(0, 170, 0), thickness: 2);
          label('${l.kind}${l.shining! ? ', shining' : ''}', r,
              cv.Scalar(0, 130, 0));
        }
        final (ok2, out) = cv.imencode('.jpg', view,
            params: cv.VecI32.fromList([cv.IMWRITE_JPEG_QUALITY, 80]));
        expect(ok2, isTrue);
        File(onCommittedPhotos
            ? 'docs/evaluations/made-up-drawings/lighting-truth-${truth.name}.jpg'
            : '$build/truth-${truth.name}.jpg')
          ..createSync(recursive: true)
          ..writeAsBytesSync(out);
        view.dispose();
      } finally {
        sheet.dispose();
      }
    }
  },
      skip: Platform.environment['KRITZEL_LIGHT_SHEETS'] == '1'
          ? false
          : 'Writes the sheets and overlays only when asked');
}
