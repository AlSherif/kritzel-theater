// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flame/components.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

/// A decodable image of the scenery: a backdrop drawing, or the sprite of a canvas item figure.
/// (Figure and drawing refs are both strings at runtime, so the kind is part of the key.)
typedef SceneryImage = ({bool drawing, String id});

/// The key of [drawing].
SceneryImage drawingImage(DrawingRef drawing) =>
    (drawing: true, id: drawing.id);

/// The key of the canvas item sprite [figure].
SceneryImage figureImage(FigureRef figure) => (drawing: false, id: figure.id);

/// The decoded scenery images of the stage, held only while a scene in the memory window
/// (the current scene and the next) needs them (see docs/modules/theater.md, "Image lifecycle").
///
/// [request] starts decodes, [ready] waits for them, [retain] releases everything else. A released
/// image is disposed only on [flushReleased] (the stage calls it once a frame, after removed views
/// have left the tree), so an image is never disposed while a view may still draw it. A decode
/// that ends after its image was released is disposed at once (no view ever got it).
class SceneDrawings {
  SceneDrawings(this._decode);

  final Future<Sprite?> Function(SceneryImage image) _decode;
  final Map<SceneryImage, _Entry> _entries = {};
  final List<Sprite> _released = [];
  var _closed = false;

  /// The decoded sprite of [image]; null while it decodes, when it is missing or broken, or when it
  /// is not held.
  Sprite? sprite(SceneryImage image) => _entries[image]?.sprite;

  /// The images held now (decoded or decoding).
  Set<SceneryImage> get held => {..._entries.keys};

  /// Starts decoding every image of [images] that is not held yet.
  void request(Iterable<SceneryImage> images) {
    if (_closed) return;
    for (final image in images) {
      if (_entries.containsKey(image)) continue;
      final entry = _Entry();
      _entries[image] = entry;
      entry.done = _decode(image).then((sprite) {
        entry.finished = true;
        if (_closed || entry.released) {
          sprite?.image.dispose();
        } else {
          entry.sprite = sprite;
        }
      });
    }
  }

  /// Whether every image of [images] is held and has finished decoding.
  bool isReady(Iterable<SceneryImage> images) =>
      images.every((image) => _entries[image]?.finished ?? false);

  /// Completes when every held image of [images] has finished decoding (missing or broken
  /// included).
  Future<void> ready(Iterable<SceneryImage> images) => Future.wait([
        for (final image in images)
          if (_entries[image] case final entry?) entry.done,
      ]);

  /// Releases every held image not in [keep]; a later [request] decodes it again.
  void retain(Set<SceneryImage> keep) {
    _entries.removeWhere((image, entry) {
      if (keep.contains(image)) return false;
      entry.released = true;
      if (entry.sprite case final sprite?) _released.add(sprite);
      entry.sprite = null;
      return true;
    });
  }

  /// Disposes the images released since the last call.
  void flushReleased() {
    for (final sprite in _released) {
      sprite.image.dispose();
    }
    _released.clear();
  }

  /// Releases and disposes everything now; decodes that end later are disposed at once.
  void close() {
    _closed = true;
    retain(const {});
    flushReleased();
  }
}

class _Entry {
  Sprite? sprite;
  var released = false;
  var finished = false;
  late final Future<void> done;
}
