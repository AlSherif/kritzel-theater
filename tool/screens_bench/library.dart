// SPDX-License-Identifier: AGPL-3.0-or-later

// What the screens bench shows (plan design-speed-check, T1): the app's sample pack (made-up
// drawings), 200 made-up figures in pictures of their own, three sounds. No real drawing,
// nothing from `samples/`. It uses no look, so the same file fills the library of a version
// before the batch "Themes & design" (the baseline of the memory walk).

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/app/sample_install.dart';
import 'package:kritzel_theater/features/audio/recordings/presentation/recording_providers.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

/// The pictures the 200 figures are cut from, and how many figures each brings.
const _benchPictures = 10, _figuresPerPicture = 20;

/// The sample pack's sprites the 200 figures wear, in turn.
const _sprites = [
  'sample-boats-0',
  'sample-boats-1',
  'sample-dog-0',
  'sample-dog-1',
  'sample-elephant-0',
  'sample-elephant-1',
  'sample-kitchen-0',
  'sample-kitchen-1',
  'sample-knights-0',
  'sample-street-0',
];

const _names = ['Mira', 'Bruno', 'Otter', 'Lotte', 'Pip', 'Tiger', 'Olga'];

/// The library the bench walks through, and what its screens open.
final class BenchLibrary {
  BenchLibrary._(this.figures, this.pictures, this.picture, this.fresh,
      this.jpeg, this.sound);

  /// How many figures and pictures the library holds.
  final int figures, pictures;

  /// A picture with cut figures and the AI's answer, and one nobody cut yet.
  final Drawing picture, fresh;

  /// That first picture's image.
  final Uint8List jpeg;

  /// A sound of the library.
  final String sound;

  static const stageSet = StageSetId('sample-set-knights');
  static const story = StoryId('sample-story-knights-en');

  /// Whether the library of [container] is filled already. Filling it starts work in the
  /// background (background plates, measured looks), so a run that fills doesn't measure.
  static Future<bool> isFilled(ProviderContainer container) async =>
      (await container.read(drawingLibraryProvider).drawings()).length >=
      8 + _benchPictures + 1;

  /// Fills the library of [container] where it isn't yet and reads what the screens open.
  static Future<BenchLibrary> fill(ProviderContainer container) async {
    final filled = await isFilled(container);
    if (!filled) await runSampleInstall(container);
    final library = container.read(drawingLibraryProvider);
    Future<Uint8List> asset(String name) async =>
        (await rootBundle.load('assets/$name')).buffer.asUint8List();
    final jpeg = await asset('samples/drawings/sample-knights.jpg');
    var drawings = await library.drawings();
    if (!filled) {
      await _addFigures(library, asset);
      await library.addDrawing(jpeg);
      drawings = await library.drawings();
    }
    final figures = await library.figures();
    Drawing? fresh, picture;
    for (final d in drawings) {
      if (d.id.value == 'sample-knights') picture = d;
      if (!d.id.value.startsWith('sample-') &&
          (await library.figures(drawing: d.id)).isEmpty) {
        fresh = d;
      }
    }
    final sounds = container.read(recordingLibraryProvider);
    if ((await sounds.recordings()).isEmpty) {
      for (final name in ['Hello there', 'A roar', 'The end']) {
        final path = await sounds.newTakePath();
        await File(path).parent.create(recursive: true);
        await File(path).writeAsBytes(_silence(const Duration(seconds: 2)));
        await sounds.add(path,
            name: name, duration: const Duration(seconds: 2));
      }
    }
    return BenchLibrary._(figures.length, drawings.length, picture!, fresh!,
        jpeg, (await sounds.recordings()).first.id.value);
  }

  static Future<void> _addFigures(
      DrawingLibrary library, Future<Uint8List> Function(String) asset) async {
    final sprites = <(Uint8List, Uint8List)>[
      for (final s in _sprites)
        (
          await asset('samples/drawings/$s.png'),
          await asset('samples/drawings/$s.mask.png')
        ),
    ];
    final sheet = await asset('samples/drawings/sample-dog.jpg');
    for (var p = 0; p < _benchPictures; p++) {
      final picture = await library.addDrawing(sheet);
      await library.saveFigures(picture.id, [
        for (var i = 0; i < _figuresPerPicture; i++)
          FigureDraft(
            spritePng: sprites[(p * 3 + i) % sprites.length].$1,
            maskPng: sprites[(p * 3 + i) % sprites.length].$2,
            box: PixelBox(
                x: 20 + (i % 5) * 200,
                y: 20 + (i ~/ 5) * 200,
                width: 180,
                height: 180),
            defaultRole: DefaultRole.values[i % DefaultRole.values.length],
            name: '${_names[(p + i) % _names.length]} ${p * 20 + i + 1}',
          ),
      ]);
    }
  }
}

/// A WAV file of silence: a sound for the library that is nobody's.
Uint8List _silence(Duration length) {
  const rate = 8000;
  final samples = rate * length.inMilliseconds ~/ 1000;
  final bytes = BytesBuilder();
  void text(String s) => bytes.add(s.codeUnits);
  void word(int v, int size) =>
      bytes.add([for (var i = 0; i < size; i++) v >> (8 * i) & 255]);
  text('RIFF');
  word(36 + samples * 2, 4);
  text('WAVEfmt ');
  word(16, 4);
  word(1, 2);
  word(1, 2);
  word(rate, 4);
  word(rate * 2, 4);
  word(2, 2);
  word(16, 2);
  text('data');
  word(samples * 2, 4);
  bytes.add(Uint8List(samples * 2));
  return bytes.toBytes();
}
