// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:opencv_dart/opencv_dart.dart' as cv;

// The sample pack's privacy check (plan sample-stories, Decision 4): every image the pack ships
// on contact sheets (one per drawing: the drawing, its plates, its cut-outs on white), and every
// name and text the AI gave in `texts.txt`, for the owner to confirm before a pack is shipped.

const _tile = 360;
const _label = 34;
const _columns = 4;

/// Writes the contact sheets and `texts.txt` of the pack in [pack] into [out].
void writeContactSheets(Directory pack, Directory out) {
  out.createSync(recursive: true);
  final manifest =
      jsonDecode(File('${pack.path}/manifest.json').readAsStringSync()) as Map;
  final texts = StringBuffer();
  for (final id in (manifest['drawings'] as List).cast<String>()) {
    final json =
        jsonDecode(File('${pack.path}/drawings/$id.json').readAsStringSync())
            as Map;
    final result = json['analysis']['result'] as Map;
    final drawing = result['drawing'] as Map;
    texts
      ..writeln('# $id')
      ..writeln('title: ${drawing['title']}')
      ..writeln('summary: ${drawing['summary']}')
      ..writeln('stage set title: ${drawing['stageSetTitle']}')
      ..writeln('setting: ${drawing['setting']}');
    final findings = (result['figures'] as List).cast<Map>();
    for (final (i, f) in findings.indexed) {
      texts.writeln('finding $i: ${f['name']} (${f['what']}): ${f['summary']}');
    }
    final tiles = <(String, cv.Mat)>[
      (id, _read('${pack.path}/drawings/$id.jpg')),
      for (final plate in (json['plates'] as List).cast<Map>())
        (
          plate['id'] as String,
          _read('${pack.path}/drawings/${plate['id']}.jpg')
        ),
      for (final c in (json['cutOuts'] as List).cast<Map>())
        (c['id'] as String, _onWhite('${pack.path}/drawings/${c['id']}.png')),
    ];
    for (final c in (json['cutOuts'] as List).cast<Map>()) {
      texts.writeln('cut-out ${c['id']}: family name ${c['name']}, '
          'finding ${c['finding']}');
    }
    texts.writeln();
    cv.imwrite('${out.path}/$id.jpg', _sheet(tiles));
  }
  for (final id in (manifest['stories'] as List).cast<String>()) {
    final story = (jsonDecode(
            File('${pack.path}/stories/$id.story.json').readAsStringSync())
        as Map)['story'] as Map;
    final script = (story['content'] as Map)['script'] as Map;
    texts
      ..writeln('# $id (${story['language']}): ${story['title']}')
      ..writeln('cast: ${[
        for (final c in (script['cast'] as List).cast<Map>()) c['name']
      ].join(', ')}');
    for (final scene in (script['scenes'] as List).cast<Map>()) {
      void lines(List<Object?> steps) {
        for (final step in steps.cast<Map>()) {
          if (step['type'] == 'say') {
            final speaker = step['speaker'] as Map;
            texts
                .writeln('  ${speaker['role'] ?? 'narrator'}: ${step['text']}');
          } else if (step['type'] == 'together') {
            lines(step['steps'] as List);
          }
        }
      }

      lines(scene['timeline'] as List);
      if (scene['stageWish'] != null) {
        texts.writeln('  wish: ${scene['stageWish']}');
      }
    }
    texts.writeln();
  }
  File('${out.path}/texts.txt').writeAsStringSync(texts.toString());
}

cv.Mat _read(String path) => cv.imread(path, flags: cv.IMREAD_COLOR);

/// A cut-out's sprite (RGBA) over white.
cv.Mat _onWhite(String path) {
  final rgba = cv.imread(path, flags: cv.IMREAD_UNCHANGED);
  final channels = cv.split(rgba);
  final bgr = cv.merge(cv.VecMat.fromList(channels.toList().sublist(0, 3)));
  final white = cv.Mat.fromScalar(
      rgba.rows, rgba.cols, cv.MatType.CV_8UC3, cv.Scalar.all(255));
  bgr.copyTo(white, mask: channels[3]);
  return white;
}

/// The [tiles] in a grid, each fitted into a square with its label below.
cv.Mat _sheet(List<(String, cv.Mat)> tiles) {
  final rows = (tiles.length + _columns - 1) ~/ _columns;
  final sheet = cv.Mat.fromScalar(rows * (_tile + _label), _columns * _tile,
      cv.MatType.CV_8UC3, cv.Scalar(235, 235, 235));
  for (final (i, (label, image)) in tiles.indexed) {
    final scale =
        (_tile - 8) / (image.cols > image.rows ? image.cols : image.rows);
    final w = (image.cols * scale).round(), h = (image.rows * scale).round();
    final small = cv.resize(image, (w, h), interpolation: cv.INTER_AREA);
    final x = (i % _columns) * _tile + (_tile - w) ~/ 2;
    final y = (i ~/ _columns) * (_tile + _label) + (_tile - h) ~/ 2;
    small.copyTo(sheet.region(cv.Rect(x, y, w, h)));
    cv.putText(
        sheet,
        label,
        cv.Point((i % _columns) * _tile + 6,
            (i ~/ _columns) * (_tile + _label) + _tile + 22),
        cv.FONT_HERSHEY_SIMPLEX,
        0.55,
        cv.Scalar(0, 0, 0));
  }
  return sheet;
}
