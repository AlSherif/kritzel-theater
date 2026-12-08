// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

import '../domain/stage_port.dart';
import '../domain/theater_images.dart';
import 'figure_component.dart';
import 'placeholder_sprite.dart';
import 'stage_geometry.dart';

/// The Flame stage: a fixed 1600 × 900 world (ADR-0007) that performs what the timeline runner
/// asks for. All timing runs on the game clock.
///
/// In this version every scene transition is a cut, every backdrop is plain paper and a travel
/// waits its duration (scenery, transitions and the travel scroll come with player-scenery).
/// Captions are not drawn here: [caption] feeds the Flutter caption overlay.
class TheaterGame extends FlameGame implements StagePort {
  TheaterGame({required List<CastMember> cast, required TheaterImages images})
      : _cast = {for (final member in cast) member.id: member},
        _images = images,
        super(
          camera: CameraComponent.withFixedResolution(
            width: StageGeometry.width,
            height: StageGeometry.height,
          ),
        );

  final Map<RoleId, CastMember> _cast;
  final TheaterImages _images;

  /// The caption on screen; null = none. Disposed by the screen that owns the game.
  final ValueNotifier<Caption?> caption = ValueNotifier(null);

  final Map<FigureRef, Sprite?> _sprites = {};
  final Map<RoleId, FigureComponent> _onStage = {};
  late final RectangleComponent _backdrop;

  /// The figures on stage, by role (for tests and the scenery layer).
  Map<RoleId, FigureComponent> get figures => Map.unmodifiable(_onStage);

  @override
  Future<void> onLoad() async {
    camera.viewfinder.anchor = Anchor.topLeft;
    _backdrop = RectangleComponent(
      size: Vector2(StageGeometry.width, StageGeometry.height),
      paint: Paint()..color = Color(Fill.paper.argb),
      priority: -1,
    );
    world.add(_backdrop);
    // Decode every cast sprite before the show starts, so scene changes never wait for images.
    await Future.wait([
      for (final figure in {for (final m in _cast.values) m.figure})
        _loadSprite(figure).then((sprite) => _sprites[figure] = sprite),
    ]);
  }

  Future<Sprite?> _loadSprite(FigureRef figure) async {
    try {
      final Uint8List? bytes = await _images.figure(figure);
      if (bytes == null) return null;
      return Sprite(await decodeImageFromList(bytes));
    } on Object {
      return null; // A missing or broken image shows the placeholder.
    }
  }

  @override
  Future<void> beginScene(int index, Scene scene) async {
    for (final figure in _onStage.values) {
      figure.removeFromParent();
    }
    _onStage.clear();
    _backdrop.paint.color = Color(Fill.paper.argb);
    for (final placement in scene.onStage) {
      _place(placement.role, StageGeometry.position(placement.at),
          placement.facing);
    }
  }

  @override
  Future<void> scroll(Travel travel) => wait(travel.duration);

  @override
  Future<void> animate(TimelineStep step) {
    switch (step) {
      case EnterStep(:final role, :final to, :final from, :final duration):
        final target = StageGeometry.position(to);
        _onStage.remove(role)?.removeFromParent();
        final figure = _place(
            role, target, from == StageSide.left ? Facing.right : Facing.left);
        figure.position.x = _offstageX(figure, from);
        return figure.walkTo(target, duration);
      case ExitStep(:final role, :final toward, :final duration):
        final figure = _onStage[role];
        if (figure == null) return wait(duration);
        final target = Vector2(_offstageX(figure, toward), figure.position.y);
        return figure.walkTo(target, duration).then((_) {
          if (identical(_onStage[role], figure)) _onStage.remove(role);
          figure.removeFromParent();
        });
      case MoveStep(:final role, :final to, :final duration):
        final figure = _onStage[role];
        if (figure == null) return wait(duration);
        return figure.walkTo(StageGeometry.position(to), duration);
      case GestureStep(:final role, :final duration):
        final figure = _onStage[role];
        if (figure == null) return wait(duration);
        return switch (step) {
          BounceStep(:final times) => figure.bounce(times, duration),
          WiggleStep() => figure.wiggle(duration),
          SpinStep(:final turns) => figure.spin(turns, duration),
          FlipStep() => figure.flip(duration),
          ScaleStep(:final factor) => figure.scaleTo(factor, duration),
        };
      case SayStep() || WaitStep() || TogetherStep():
        throw ArgumentError.value(step, 'step', 'not a visual step');
    }
  }

  @override
  Future<void> wait(Duration duration) {
    if (duration <= Duration.zero) return Future.value();
    final done = Completer<void>();
    add(TimerComponent(
      period: duration.inMicroseconds / Duration.microsecondsPerSecond,
      removeOnFinish: true,
      onTick: done.complete,
    ));
    return done.future;
  }

  @override
  void onRemove() {
    // Release the decoded sprites (native memory) when the stage goes away.
    for (final sprite in _sprites.values) {
      sprite?.image.dispose();
    }
    _sprites.clear();
    super.onRemove();
  }

  @override
  void showCaption(Caption caption) => this.caption.value = caption;

  @override
  void clearCaption() => caption.value = null;

  FigureComponent _place(RoleId role, Vector2 foot, Facing facing) {
    final member = _cast[role];
    final figureRef = member?.figure ?? FigureRef(role.value);
    final sprite = _sprites[figureRef];
    final PositionComponent art;
    final Vector2 size;
    if (sprite != null && sprite.srcSize.y > 0) {
      size = Vector2(
          StageGeometry.figureHeight * sprite.srcSize.x / sprite.srcSize.y,
          StageGeometry.figureHeight);
      art = SpriteComponent(sprite: sprite);
    } else {
      size = Vector2(StageGeometry.figureHeight * placeholderAspectRatio,
          StageGeometry.figureHeight);
      art = PlaceholderSprite(
          figure: figureRef, label: member?.name ?? role.value, size: size);
    }
    final figure = FigureComponent(
      role: role,
      facing: facing,
      art: size,
      artComponent: art,
      position: foot.clone(),
    );
    _onStage[role] = figure;
    world.add(figure);
    return figure;
  }

  /// The x of a foot point just outside the stage on [side], so the whole figure is hidden.
  double _offstageX(FigureComponent figure, StageSide side) {
    final half = figure.currentWidth / 2 + 8;
    return side == StageSide.left ? -half : StageGeometry.width + half;
  }
}
