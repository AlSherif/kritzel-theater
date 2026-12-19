// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

import '../domain/sprite_turn.dart';
import '../domain/theater_images.dart';
import 'placeholder_sprite.dart';
import 'stage_geometry.dart';

/// One stage-sized view of a [Backdrop] (1600 × 900 units, origin top-left).
///
/// [ImageBackdrop]: the drawing scaled to fit inside the stage (contain), centered, on paper color;
/// a missing or undecodable drawing shows plain paper. [CanvasBackdrop]: the fill (solid, or a
/// vertical gradient top → bottom) plus its items as static figures (placeholder if the sprite is
/// missing) standing on their foot point, `scale` × the figure base height, turned to their
/// `facing` by the display rule for the sprite's orientation ([spritePose]: mirrored, or a
/// sprite drawn from above rotated about its centre), painted in list order back to front.
/// Nothing in a backdrop animates.
class BackdropComponent extends PositionComponent {
  BackdropComponent({
    required this.backdrop,
    required Sprite? Function(FigureRef figure) figureSprite,
    SpriteOrientation Function(FigureRef figure)? figureOrientation,
    required Sprite? Function(DrawingRef drawing) drawingSprite,
    super.position,
  })  : topColor = _fillColors(backdrop).$1,
        bottomColor = _fillColors(backdrop).$2,
        super(size: Vector2(StageGeometry.width, StageGeometry.height)) {
    switch (backdrop) {
      case ImageBackdrop(:final drawing):
        final sprite = drawingSprite(drawing);
        if (sprite != null && sprite.srcSize.x > 0 && sprite.srcSize.y > 0) {
          final rect = containRect(sprite.srcSize);
          drawingRect = rect;
          add(SpriteComponent(
            sprite: sprite,
            position: Vector2(rect.left, rect.top),
            size: Vector2(rect.width, rect.height),
          ));
        }
      case ScreenBackdrop():
        // Unresolved (`stories` resolves screens before playing): plain paper.
        break;
      case CanvasBackdrop(:final items):
        for (final (index, item) in items.indexed) {
          final sprite = figureSprite(item.figure);
          final orientation = sprite == null
              ? SpriteOrientation.sideRight
              : figureOrientation?.call(item.figure) ??
                  SpriteOrientation.sideRight;
          final component = _item(item, sprite, orientation)..priority = index;
          this.items.add(component);
          add(component);
        }
    }
    _fill = topColor == bottomColor
        ? (Paint()..color = topColor)
        : (Paint()
          ..shader = ui.Gradient.linear(
            Offset.zero,
            const Offset(0, StageGeometry.height),
            [topColor, bottomColor],
          ));
  }

  final Backdrop backdrop;

  /// Fill color at the top and at the bottom edge (equal for a solid fill and for paper).
  final Color topColor;
  final Color bottomColor;

  /// Where the drawing of an [ImageBackdrop] is drawn (stage units); null = plain paper.
  Rect? drawingRect;

  /// The items of a [CanvasBackdrop], in list order (back to front).
  final List<PositionComponent> items = [];

  late final Paint _fill;

  @override
  void render(Canvas canvas) => canvas.drawRect(size.toRect(), _fill);

  static (Color, Color) _fillColors(Backdrop backdrop) => switch (backdrop) {
        ImageBackdrop() || ScreenBackdrop() => (
            Color(Fill.paper.argb),
            Color(Fill.paper.argb)
          ),
        CanvasBackdrop(fill: SolidFill(:final argb)) => (
            Color(argb),
            Color(argb)
          ),
        CanvasBackdrop(fill: GradientFill(:final topArgb, :final bottomArgb)) =>
          (Color(topArgb), Color(bottomArgb)),
      };

  /// The largest rectangle with the aspect of [imageSize] that fits the stage, centered.
  static Rect containRect(Vector2 imageSize) {
    final factor = (StageGeometry.width / imageSize.x) <
            (StageGeometry.height / imageSize.y)
        ? StageGeometry.width / imageSize.x
        : StageGeometry.height / imageSize.y;
    final width = imageSize.x * factor;
    final height = imageSize.y * factor;
    return Rect.fromLTWH((StageGeometry.width - width) / 2,
        (StageGeometry.height - height) / 2, width, height);
  }

  static PositionComponent _item(
      BackdropItem item, Sprite? sprite, SpriteOrientation orientation) {
    final height = StageGeometry.figureHeight * item.scale;
    final PositionComponent art;
    final double width;
    if (sprite != null && sprite.srcSize.y > 0) {
      width = height * sprite.srcSize.x / sprite.srcSize.y;
      art = SpriteComponent(sprite: sprite);
    } else {
      width = height * placeholderAspectRatio;
      art =
          PlaceholderSprite(figure: item.figure, size: Vector2(width, height));
    }
    final pose = spritePose(orientation, item.facing);
    final foot = StageGeometry.position(item.at);
    art
      ..size = Vector2(width, height)
      ..scale = Vector2(pose.mirrored ? -1 : 1, 1);
    if (orientation.view == SpriteView.top) {
      // Seen from above: turned about its centre, which stays above the foot point.
      return art
        ..anchor = Anchor.center
        ..position = foot - Vector2(0, height / 2)
        ..angle = -pose.rotationDeg * math.pi / 180;
    }
    return art
      ..anchor = Anchor.bottomCenter
      ..position = foot;
  }
}
