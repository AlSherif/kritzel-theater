// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:kritzel_theater/features/resources/resources.dart' show SkyKind;
import 'package:kritzel_theater/features/stories/stories_model.dart';

import '../../effects/effects.dart';
import '../../lighting/lighting.dart'
    show
        CloudWeather,
        DrawnClouds,
        LayerCloud,
        LayerLight,
        LitBackdrop,
        PlateCloud,
        PlateSkyCover,
        drawingPixels,
        StageCloud,
        skyCoverMargin;
import '../domain/sprite_turn.dart';
import '../domain/theater_images.dart';
import 'placeholder_sprite.dart';

/// One stage-sized view of a [Backdrop] (1600 × 900 units, origin top-left).
///
/// [ImageBackdrop]: the drawing scaled to fit inside the stage (contain), centered, on paper color;
/// a missing or undecodable drawing shows plain paper. [CanvasBackdrop]: the fill (solid, or a
/// vertical gradient top → bottom) plus its items as static figures (placeholder if the sprite is
/// missing) standing on their foot point, `scale` × the figure base height, turned to their
/// `facing` by the display rule for the sprite's orientation ([spritePose]: mirrored, or a
/// sprite drawn from above rotated about its centre), painted in list order back to front.
/// Nothing in a backdrop animates.
///
/// Light layers (plan lights-and-toolkit, Decision 1): an [ImageBackdrop]'s [layers] (the light
/// figures a stage set screen's flat image leaves out, such as a drawn sun) stand over the
/// drawing as canvas items stand, placed in the drawing's rectangle; one whose sprite is missing
/// is left out, as the flat image would leave it. The stage's light layer hides and shows them
/// ([lightItems]) by the time of day.
///
/// Drawn clouds (plan drawn-clouds): an [ImageBackdrop]'s [clouds] (the cloud figures a stage set
/// screen's flat image leaves out, and the clouds still painted on its plate) and a
/// [CanvasBackdrop]'s items whose figure is a cloud ([figureSky]) play in one [DrawnClouds] over
/// the drawing, behind the light layers and the other items, inside the picture: the weather
/// ([cloudWeather]) darkens them and the wind moves the cut-out ones.
///
/// The picture (plan lighting-part, P3): a stage set screen's flat image shows its plate at
/// [picture] (fractions of the image), on paper; [pictureRect] is that part of [drawingRect],
/// the stage opening. [drawingRect] stays where the whole image is drawn: plate lights' boxes and
/// light layers' places are fractions of it.
class BackdropComponent extends PositionComponent implements LitBackdrop {
  BackdropComponent({
    required this.backdrop,
    required Sprite? Function(FigureRef figure) figureSprite,
    SpriteOrientation Function(FigureRef figure)? figureOrientation,
    required Sprite? Function(DrawingRef drawing) drawingSprite,
    List<LayerLight> layers = const [],
    List<StageCloud> clouds = const [],
    List<SpriteBox> skyBodies = const [],
    SkyKind? Function(FigureRef figure)? figureSky,
    CloudWeather Function() cloudWeather = _still,
    this.picture,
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
            priority: -1,
          ));
        }
        final area = drawingRect ??
            const Rect.fromLTWH(
                0, 0, StageGeometry.width, StageGeometry.height);
        final cloudLayers = <PositionComponent>[];
        final plates = <Rect>[];
        for (final cloud in clouds) {
          switch (cloud) {
            case LayerCloud(:final figure):
              final sprite = figureSprite(figure);
              if (sprite == null || sprite.srcSize.y <= 0) continue;
              cloudLayers.add(_layerItem(
                  cloud.x,
                  cloud.y,
                  cloud.scale,
                  cloud.facing,
                  sprite,
                  figureOrientation?.call(figure) ??
                      SpriteOrientation.sideRight,
                  area));
            case PlateCloud(:final box):
              if (drawingRect != null && box.usable) {
                plates.add(narrowed(area, box));
              }
          }
        }
        if (cloudLayers.isNotEmpty || plates.isNotEmpty) {
          drawnClouds = DrawnClouds(
              picture: narrowed(area, picture),
              layers: cloudLayers,
              plates: plates,
              weather: cloudWeather);
          add(drawnClouds!);
        }
        // A sun, moon or star painted on the drawing gets a cover of sky for the times that
        // hide it (owner, 2026-12-31), over the drawing (added after it, at its priority) and
        // under everything else, the drawn clouds included.
        if (sprite != null && drawingRect != null) {
          final pixels = drawingPixels(sprite.image);
          for (final box in skyBodies) {
            final wide = SpriteBox(
              math.max(0, box.left - box.width * skyCoverMargin),
              math.max(0, box.top - box.height * skyCoverMargin),
              math.min(1, box.right + box.width * skyCoverMargin),
              math.min(1, box.bottom + box.height * skyCoverMargin),
            );
            final at = narrowed(area, wide);
            final from = sprite.srcPosition, of = sprite.srcSize;
            final cover = PlateSkyCover(
              image: sprite.image,
              pixels: pixels,
              source: Rect.fromLTRB(
                from.x + (at.left - area.left) / area.width * of.x,
                from.y + (at.top - area.top) / area.height * of.y,
                from.x + (at.right - area.left) / area.width * of.x,
                from.y + (at.bottom - area.top) / area.height * of.y,
              ),
              atEdge: (
                left: wide.left <= 0,
                top: wide.top <= 0,
                right: wide.right >= 1,
                bottom: wide.bottom >= 1,
              ),
              position: Vector2(at.left, at.top),
              size: Vector2(at.width, at.height),
              priority: -1,
            );
            skyCovers.add((box: box, cover: cover));
            add(cover);
          }
        }
        for (final (index, layer) in layers.indexed) {
          final sprite = figureSprite(layer.figure);
          if (sprite == null || sprite.srcSize.y <= 0) continue;
          final orientation = figureOrientation?.call(layer.figure) ??
              SpriteOrientation.sideRight;
          final item = _layerItem(layer.x, layer.y, layer.scale, layer.facing,
              sprite, orientation, area)
            ..priority = 1 + index;
          lightItems.add((light: layer, item: item));
          add(item);
        }
      case ScreenBackdrop():
        // Unresolved (`stories` resolves screens before playing): plain paper.
        break;
      case CanvasBackdrop(:final items):
        final cloudItems = <PositionComponent>[];
        for (final (index, item) in items.indexed) {
          final sprite = figureSprite(item.figure);
          final orientation = sprite == null
              ? SpriteOrientation.sideRight
              : figureOrientation?.call(item.figure) ??
                  SpriteOrientation.sideRight;
          final component = _item(item, sprite, orientation)
            ..priority = 1 + index;
          this.items.add(component);
          if (sprite != null && figureSky?.call(item.figure) == SkyKind.cloud) {
            cloudItems.add(component);
          } else {
            add(component);
          }
        }
        if (cloudItems.isNotEmpty) {
          drawnClouds = DrawnClouds(
              picture: const Rect.fromLTWH(
                  0, 0, StageGeometry.width, StageGeometry.height),
              layers: cloudItems,
              weather: cloudWeather);
          add(drawnClouds!);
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

  @override
  final Backdrop backdrop;

  /// Fill color at the top and at the bottom edge (equal for a solid fill and for paper).
  final Color topColor;
  final Color bottomColor;

  /// Where the drawing of an [ImageBackdrop] is drawn (stage units); null = plain paper.
  @override
  Rect? drawingRect;

  /// Where the picture lies in the drawing (fractions of it); null: the whole drawing.
  final SpriteBox? picture;

  /// The stage opening of this view (stage units): [drawingRect] narrowed to [picture], equal to
  /// it without one; null without a drawing.
  @override
  Rect? get pictureRect => switch (drawingRect) {
        final rect? => narrowed(rect, picture),
        null => null,
      };

  /// The items of a [CanvasBackdrop], in list order (back to front).
  @override
  final List<PositionComponent> items = [];

  /// The light layers drawn over an [ImageBackdrop], back to front, with what they show.
  @override
  final List<({LayerLight light, SpriteComponent item})> lightItems = [];

  @override
  final List<({SpriteBox box, PlateSkyCover cover})> skyCovers = [];

  /// The drawn clouds of this view (plan drawn-clouds); null: none.
  DrawnClouds? drawnClouds;

  @override
  List<ui.Rect> get cloudBoxes =>
      [for (final cloud in drawnClouds?.clouds ?? const []) cloud.box];

  static CloudWeather _still() => CloudWeather.still;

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

  /// The part [picture] (fractions; null: all, or one that isn't usable) of [rect].
  static Rect narrowed(Rect rect, SpriteBox? picture) =>
      picture == null || !picture.usable
          ? rect
          : Rect.fromLTRB(
              rect.left + picture.left * rect.width,
              rect.top + picture.top * rect.height,
              rect.left + picture.right * rect.width,
              rect.top + picture.bottom * rect.height);

  /// A light or cloud layer standing in [area] (the drawing's rectangle): its centre at [x],
  /// its feet at [y] of the drawing, its height × the drawing's share of the stage height,
  /// [scale] × the base figure height, looking to [facing].
  static SpriteComponent _layerItem(double x, double y, double scale,
      Facing facing, Sprite sprite, SpriteOrientation orientation, Rect area) {
    final height = StageGeometry.figureHeight *
        scale *
        (area.height / StageGeometry.height);
    final width = height * sprite.srcSize.x / sprite.srcSize.y;
    final pose = spritePose(orientation, facing);
    final foot =
        Vector2(area.left + x * area.width, area.top + y * area.height);
    final art = SpriteComponent(sprite: sprite)
      ..size = Vector2(width, height)
      ..scale = Vector2(pose.mirrored ? -1 : 1, 1);
    if (orientation.view == SpriteView.top) {
      return art
        ..anchor = Anchor.center
        ..position = foot - Vector2(0, height / 2)
        ..angle = -pose.rotationDeg * math.pi / 180;
    }
    return art
      ..anchor = Anchor.bottomCenter
      ..position = foot;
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
