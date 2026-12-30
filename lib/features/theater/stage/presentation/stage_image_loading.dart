// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:kritzel_theater/features/stories/stories_model.dart';

import 'scene_drawings.dart';

// What `TheaterGame` decodes (review "Lighting & looks", F6: out of the game, so it stays under
// its mark): which images each scene and each role need, and the decoder itself.

/// The scenery images [scene] shows: its backdrop's and its travel tile's (drawings, and canvas
/// item figures that are not [cast] sprites).
Set<SceneryImage> sceneryOf(Scene? scene, Set<FigureRef> cast) {
  if (scene == null) return const {};
  return {
    for (final backdrop in [
      scene.backdrop,
      if (scene.travel case final travel?) travel.tile,
    ])
      ...switch (backdrop) {
        ImageBackdrop(:final drawing) => [drawingImage(drawing)],
        ScreenBackdrop() => const <SceneryImage>[],
        CanvasBackdrop(:final items) => [
            for (final item in items)
              if (!cast.contains(item.figure)) figureImage(item.figure),
          ],
      },
  };
}

/// Every figure a role plays with in [scenes]: the [cast] figures, placements' figures,
/// transformations' figures and custom particles' cut-outs.
Set<FigureRef> roleFiguresOf(Iterable<FigureRef> cast, List<Scene> scenes) {
  final found = {...cast};
  void walk(List<TimelineStep> steps) {
    for (final step in steps) {
      switch (step) {
        case TransformStep(:final to):
          found.add(to);
        // A custom particle's cut-out (plan lights-and-toolkit).
        case ParticlesStep(spec: ParticleSpec(:final sprite?)):
          found.add(sprite);
        case TogetherStep(:final steps):
          walk(steps);
        default:
          break;
      }
    }
  }

  for (final scene in scenes) {
    for (final placement in scene.onStage) {
      if (placement.figure case final figure?) found.add(figure);
    }
    walk([...?scene.travel?.during, ...scene.timeline]);
  }
  return found;
}

/// Decodes the image [bytes] gives, at most [maxSide] pixels on its longer side; null for a
/// missing or broken image (the stage shows the placeholder, or plain paper).
Future<Sprite?> decodeSprite(Future<Uint8List?> Function() bytes,
    {int? maxSide}) async {
  ui.ImageDescriptor? descriptor;
  ui.Codec? codec;
  try {
    final data = await bytes();
    if (data == null) return null;
    if (maxSide == null) return Sprite(await decodeImageFromList(data));
    final buffer = await ui.ImmutableBuffer.fromUint8List(data);
    try {
      descriptor = await ui.ImageDescriptor.encoded(buffer);
    } finally {
      buffer.dispose();
    }
    final factor =
        math.min(1.0, maxSide / math.max(descriptor.width, descriptor.height));
    codec = await descriptor.instantiateCodec(
      targetWidth: math.max(1, (descriptor.width * factor).round()),
      targetHeight: math.max(1, (descriptor.height * factor).round()),
    );
    return Sprite((await codec.getNextFrame()).image);
  } on Object {
    return null;
  } finally {
    codec?.dispose();
    descriptor?.dispose();
  }
}
