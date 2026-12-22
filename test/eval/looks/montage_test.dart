// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lays the looks lab's tour pictures out as labelled montages for the report (plan
/// looks-spike, T6). Skipped unless `KRITZEL_LOOKS_MONTAGE` names a montage list: lines
/// `<montage name>: <picture>, <picture>, …` (pictures by file name without `.png`). Reads the
/// pictures from `KRITZEL_LOOKS_SHOTS` (default `build/eval/looks/shots`) and writes PNG
/// montages to `KRITZEL_LOOKS_MONTAGES` (default `build/eval/looks/montages`); the labels need
/// the Roboto of Flutter's cache. Turn them into small JPEGs with `sips`.
/// `KRITZEL_LOOKS_COLUMNS` sets the columns (e.g. 3: one written story's scenes a row).
void main() {
  final env = Platform.environment;
  final list = env['KRITZEL_LOOKS_MONTAGE'];

  testWidgets('looks montages', (tester) async {
    await tester.runAsync(() async {
      final flutter = Platform.environment['FLUTTER_ROOT'] ??
          File(Platform.resolvedExecutable).parent.parent.parent.parent.path;
      final font =
          File('$flutter/bin/cache/artifacts/material_fonts/Roboto-Medium.ttf');
      if (font.existsSync()) {
        final loader = FontLoader('Roboto')
          ..addFont(Future.value(ByteData.sublistView(font.readAsBytesSync())));
        await loader.load();
      }
      final shots = env['KRITZEL_LOOKS_SHOTS'] ?? 'build/eval/looks/shots';
      final out = env['KRITZEL_LOOKS_MONTAGES'] ?? 'build/eval/looks/montages';
      Directory(out).createSync(recursive: true);
      for (final line in File(list!).readAsLinesSync()) {
        if (!line.contains(':') || line.trim().startsWith('#')) continue;
        final name = line.substring(0, line.indexOf(':')).trim();
        final pictures = [
          for (final p in line.substring(line.indexOf(':') + 1).split(','))
            if (p.trim().isNotEmpty) p.trim()
        ];
        await _montage(name, pictures, shots, out);
      }
    });
  }, skip: list == null || list.isEmpty, timeout: Timeout.none);
}

const _cellWidth = 400.0;
const _label = 22.0;

Future<void> _montage(
    String name, List<String> pictures, String shots, String out) async {
  final images = <(String, ui.Image)>[];
  for (final p in pictures) {
    final file = File('$shots/$p.png');
    if (!file.existsSync()) {
      // ignore: avoid_print
      print('missing $p');
      continue;
    }
    final codec = await ui.instantiateImageCodec(file.readAsBytesSync(),
        targetWidth: _cellWidth.toInt());
    images.add((p, (await codec.getNextFrame()).image));
  }
  if (images.isEmpty) return;
  final columns =
      int.tryParse(Platform.environment['KRITZEL_LOOKS_COLUMNS'] ?? '') ??
          (images.length <= 4 ? images.length : (images.length <= 6 ? 3 : 4));
  final rows = (images.length / columns).ceil();
  final cellHeight = images.first.$2.height.toDouble();
  final size = Size(columns * _cellWidth, rows * (cellHeight + _label));
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawRect(Offset.zero & size, Paint()..color = const Color(0xFF222222));
  for (final (i, (label, image)) in images.indexed) {
    final x = (i % columns) * _cellWidth;
    final y = (i ~/ columns) * (cellHeight + _label);
    canvas.drawImage(image, Offset(x, y + _label), Paint());
    final text = TextPainter(
      text: TextSpan(
          text: label,
          style: const TextStyle(
              fontFamily: 'Roboto', fontSize: 14, color: Color(0xFFFFFFFF))),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: _cellWidth - 8);
    text.paint(canvas, Offset(x + 6, y + 4));
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.toInt(), size.height.toInt());
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  File('$out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  // ignore: avoid_print
  print('montage $name: ${images.length} pictures');
}
