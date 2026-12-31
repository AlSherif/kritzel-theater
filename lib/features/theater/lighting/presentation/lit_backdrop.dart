// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show Backdrop;

import '../../effects/effects_model.dart' show SpriteBox;
import '../domain/stage_light_source.dart';
import 'plate_sky_cover.dart';

/// The picture the stage stands on, as the lights read it (plan lighting-part, port
/// `LitBackdrop`): the members the drawn lights read today. The stage's `BackdropComponent`
/// implements it. Flame-facing (its items are components), so it lives in `presentation/`.
abstract interface class LitBackdrop {
  /// The backdrop it shows.
  Backdrop get backdrop;

  /// Where the whole drawing is drawn on it (stage units, relative to it); null: no drawing.
  /// Plate lights' boxes are fractions of it.
  ui.Rect? get drawingRect;

  /// The stage opening (stage units, relative to it): [drawingRect] narrowed to the picture's
  /// part of the drawing; null without a drawing (plan light-rig: where the rig's "0..1 of the
  /// picture" is measured).
  ui.Rect? get pictureRect;

  /// A canvas backdrop's items, back to front.
  List<PositionComponent> get items;

  /// The light layers drawn over a drawing, back to front, with what they show.
  List<({LayerLight light, SpriteComponent item})> get lightItems;

  /// The covers over the suns painted on the drawing, each with its sun's box (fractions of
  /// the drawing): the lights hide such a sun with it while the time does.
  List<({SpriteBox box, PlateSkyCover cover})> get skyCovers;

  /// The drawn clouds' boxes now (stage units, absolute; a cut-out cloud drifts with the
  /// weather): what the night's stars keep clear of.
  List<ui.Rect> get cloudBoxes;

  /// Whether it stands in the stage's tree now.
  bool get isMounted;

  /// Where it stands on the stage now (a pan or a travel moves it).
  Vector2 get absolutePosition;
}
