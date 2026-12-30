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
///
/// The size goes through [ui.instantiateImageCodecWithSize], which every engine answers: the
/// web engine's `ImageDescriptor.encoded` knows no width or height (it throws), so reading them
/// left every drawing on the web stage as plain paper (plan web-stage-spike, the owner's check
/// of story C).
Future<Sprite?> decodeSprite(Future<Uint8List?> Function() bytes,
    {int? maxSide}) async {
  ui.Codec? codec;
  try {
    final data = await bytes();
    if (data == null) return null;
    if (maxSide == null) return Sprite(await decodeImageFromList(data));
    final buffer = await ui.ImmutableBuffer.fromUint8List(data);
    // Takes over the buffer: the engine disposes it.
    codec = await ui.instantiateImageCodecWithSize(buffer,
        getTargetSize: (width, height) => fittedSize(width, height, maxSide));
    return Sprite((await codec.getNextFrame()).image);
  } on Object {
    return null;
  } finally {
    codec?.dispose();
  }
}

/// The size an image of [width] × [height] pixels is decoded at so its longer side is at most
/// [maxSide] (never enlarged).
ui.TargetImageSize fittedSize(int width, int height, int maxSide) {
  final factor = math.min(1.0, maxSide / math.max(1, math.max(width, height)));
  return ui.TargetImageSize(
    width: math.max(1, (width * factor).round()),
    height: math.max(1, (height * factor).round()),
  );
}
