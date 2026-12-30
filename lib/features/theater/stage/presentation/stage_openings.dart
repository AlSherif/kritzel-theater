// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:kritzel_theater/features/stories/stories_model.dart';

import '../../effects/effects.dart'
    show OpeningRect, StageGeometry, restInOpening, wholeStage;
import '../domain/theater_images.dart';
import 'backdrop_component.dart';
import 'figure_component.dart';

/// The stage openings of a show (plan lights-quick-wins; plan lighting-part, P3 and P4): in a
/// scene whose backdrop is a picture the picture's rectangle is the stage opening. For a stage
/// set screen's flat image that is its plate, not the whole 16:9 image: [load] reads where the
/// picture lies in each scene drawing ([TheaterImages.picture]) once before the show, and the
/// opening is the drawn image's rectangle narrowed to it.
///
/// It holds the opening's rules the stage asks for: the opening of a backdrop
/// ([openingOf]), the mounted views' openings for the black frame ([openings]), the backdrop on
/// screen ([shownBackdrop]), where a role rests ([restAt], by its size) and where it hides
/// beside the opening ([offstage]). The views, the scenery's place and the decoded drawings
/// stay the game's; it reads them through the functions it is given.
class StageOpenings {
  StageOpenings({
    required Sprite? Function(DrawingRef drawing) drawingSprite,
    required List<BackdropComponent> Function() views,
    required Vector2 Function() scenery,
    required Backdrop? Function() sceneBackdrop,
  })  : _drawingSprite = drawingSprite,
        _views = views,
        _scenery = scenery,
        _sceneBackdrop = sceneBackdrop;

  final Sprite? Function(DrawingRef drawing) _drawingSprite;
  final List<BackdropComponent> Function() _views;
  final Vector2 Function() _scenery;
  final Backdrop? Function() _sceneBackdrop;

  /// Where the picture lies in each scene drawing (null: the whole image).
  final Map<DrawingRef, SpriteBox?> _pictures = {};

  /// Reads where the picture lies in every drawing [scenes] stand on (their travel tiles'
  /// included) from [images], each once; a failing read gives the whole image.
  Future<void> load(Iterable<Scene> scenes, TheaterImages images) async {
    final drawings = {
      for (final scene in scenes)
        for (final backdrop in [
          scene.backdrop,
          if (scene.travel case final travel?) travel.tile,
        ])
          if (backdrop case ImageBackdrop(:final drawing)) drawing,
    };
    await Future.wait([
      for (final drawing in drawings)
        images.picture(drawing).then(
            (box) => _pictures[drawing] = box?.usable == true ? box : null,
            onError: (Object _) => _pictures[drawing] = null),
    ]);
  }

  /// Where the picture lies in [backdrop]'s drawing; null: the whole image (or no drawing).
  SpriteBox? pictureOf(Backdrop backdrop) => switch (backdrop) {
        ImageBackdrop(:final drawing) => _pictures[drawing],
        _ => null,
      };

  /// The stage opening of [backdrop] (stage units; default: the one on screen now): its
  /// picture's rectangle, or the whole stage for a backdrop without a picture (or one whose
  /// picture isn't decoded).
  OpeningRect openingOf([Backdrop? backdrop]) {
    final shown = backdrop ?? shownBackdrop();
    if (shown case ImageBackdrop(:final drawing)) {
      final sprite = _drawingSprite(drawing);
      if (sprite != null && sprite.srcSize.x > 0 && sprite.srcSize.y > 0) {
        final r = BackdropComponent.narrowed(
            BackdropComponent.containRect(sprite.srcSize), pictureOf(shown));
        return (left: r.left, top: r.top, right: r.right, bottom: r.bottom);
      }
    }
    return wholeStage;
  }

  /// The stage openings now (stage units): each mounted view's picture, or the whole stage for
  /// a view without one, where the view stands (a pan or a travel moves it).
  List<ui.Rect> openings() {
    final scenery = _scenery();
    return [
      for (final view in _views())
        if (view.parent != null)
          (view.pictureRect ??
                  const ui.Rect.fromLTWH(
                      0, 0, StageGeometry.width, StageGeometry.height))
              .shift(ui.Offset(
                  view.position.x + scenery.x, view.position.y + scenery.y)),
    ];
  }

  /// The backdrop on screen now: of the mounted views the one nearest the stage's place (a
  /// travel's tile while it scrolls, a pan's new view once it is more than half in); before
  /// any view, the scene's own.
  Backdrop? shownBackdrop() {
    BackdropComponent? shown;
    var best = double.infinity;
    final scenery = _scenery();
    for (final view in _views()) {
      if (view.parent == null) continue;
      final d = (view.position + scenery).length;
      if (d < best) {
        best = d;
        shown = view;
      }
    }
    return shown?.backdrop ?? _sceneBackdrop();
  }

  /// Where a role told to rest at [at] stands (stage units): inside [backdrop]'s (default: the
  /// one on screen now) stage opening, at the picture's edge when [at] lies beside it (plan
  /// lights-quick-wins, Decision 4); with [figure] by its size, so it stands inside with its
  /// whole width and height ([size] × its art instead of its current size, for one about to be
  /// sized; plan lighting-part, P4). Off-stage points are kept.
  Vector2 restAt(StagePoint at,
      {Backdrop? backdrop, FigureComponent? figure, double? size}) {
    final factor = size ?? figure?.sizeFactor ?? 0;
    final art = figure?.artSize;
    return StageGeometry.position(restInOpening(at, openingOf(backdrop),
        halfWidth: art == null ? 0 : art.x * factor / 2,
        height: art == null ? 0 : art.y * factor));
  }

  /// A foot point just outside the stage opening on screen toward [direction] from [foot], so
  /// the whole [figure] is hidden (behind the black frame beside a picture, past the stage's
  /// edge with the whole stage open): beyond the left or right edge at the foot's height, or
  /// above the top or below the bottom edge at the foot's x. From the opening, not the stage, so
  /// an entrance beside a narrow picture comes into sight at once and a peek is seen (plan
  /// lights-quick-wins, code review).
  Vector2 offstage(
      FigureComponent figure, Vector2 foot, StageDirection direction) {
    const margin = 8.0;
    final opening = openingOf();
    final half = figure.currentWidth / 2 + margin;
    final height = figure.currentHeight;
    // Vertically: the art's centre sits half its height above the foot. A top view turns to
    // point along the move, so any of its extents may stand upright: its half-diagonal hides it
    // at every angle; other views stand as drawn.
    final vertical = figure.orientation.view == SpriteView.top
        ? math.sqrt(
                figure.currentWidth * figure.currentWidth + height * height) /
            2
        : height / 2;
    return switch (direction) {
      StageDirection.left => Vector2(opening.left - half, foot.y),
      StageDirection.right => Vector2(opening.right + half, foot.y),
      StageDirection.up =>
        Vector2(foot.x, opening.top - margin - vertical + height / 2),
      StageDirection.down =>
        Vector2(foot.x, opening.bottom + margin + vertical + height / 2),
    };
  }
}
