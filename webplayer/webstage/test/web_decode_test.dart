// SPDX-License-Identifier: AGPL-3.0-or-later

@TestOn('browser')
library;

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/stage_image_loading.dart'
    show decodeSprite;

// The stage's drawing decoder in the browser (the owner's check of story C: no background on the
// web stage). The web engine's `ImageDescriptor.encoded` knows no size, so the old decoder gave
// every drawing up as plain paper. Runs only in a browser, by hand:
// `flutter test --platform chrome test/web_decode_test.dart` (CI runs the VM tests).

void main() {
  test('a large drawing decodes in the browser, at most 2048 pixels wide',
      () async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(const ui.Rect.fromLTWH(0, 0, 3000, 1000),
        ui.Paint()..color = const ui.Color(0xFF00AA00));
    final image = await recorder.endRecording().toImage(3000, 1000);
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!
        .buffer
        .asUint8List();
    image.dispose();
    final sprite = await decodeSprite(() async => png, maxSide: 2048);
    expect(sprite, isNotNull);
    expect((sprite!.srcSize.x, sprite.srcSize.y), (2048, 683));
  });
}
