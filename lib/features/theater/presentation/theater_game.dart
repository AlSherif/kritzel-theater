// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/scheduler.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

import '../domain/sprite_turn.dart';
import '../domain/stage_port.dart';
import '../domain/stage_style.dart';
import '../domain/theater_images.dart';
import 'backdrop_component.dart';
import 'curtain_component.dart';
import 'figure_component.dart';
import 'placeholder_sprite.dart';
import 'scene_drawings.dart';
import 'stage_geometry.dart';
import 'stage_tween.dart';
import 'stage_vignette.dart';

/// What the stage is busy with besides the roles: a scene transition, the travel scroll, or
/// nothing.
enum StageActivity { idle, fade, curtain, pan, travel }

/// The Flame stage: a fixed 1600 × 900 world (ADR-0007) that performs what the timeline runner
/// asks for. All timing runs on the game clock.
///
/// Layers, back to front: the scenery (one [BackdropComponent] per view; several while a pan or a
/// travel moves them), the roles, the curtain, the paper veil of a fade. Scene transitions and the
/// travel scroll behave as `story_script` documents them (see docs/modules/theater.md, "Scenes").
/// Captions are not drawn here: [caption] feeds the Flutter caption overlay, and [speakerHead]
/// tells a speech bubble where the speaker's head is.
///
/// Speaker cues (see docs/modules/theater.md, "Speaker cues"): while a caption shows, its role's
/// figure gets the [cueStyle] (spotlight dims the other figures); the narrator gets a vignette for
/// glow and spotlight, nothing for the moving styles. The cue ends with the caption.
///
/// Images (see docs/modules/theater.md, "Image lifecycle"): the cast sprites are decoded before
/// the show and kept until the stage goes away. The scenery images (backdrop drawings, canvas item
/// figures outside the cast) are held per scene in [SceneDrawings]: the current scene's and the
/// next one's (after the last scene: the first, for a replay).
class TheaterGame extends FlameGame implements StagePort {
  /// [scenes] tells the stage which scenery images to decode ahead of each scene.
  TheaterGame({
    required List<CastMember> cast,
    required List<Scene> scenes,
    required TheaterImages images,
    SpeakerCueStyle cueStyle = SpeakerCueStyle.none,
  })  : _cast = {for (final member in cast) member.id: member},
        _cueStyle = cueStyle,
        _scenes = List.unmodifiable(scenes),
        _images = images,
        super(
          camera: CameraComponent.withFixedResolution(
            width: StageGeometry.width,
            height: StageGeometry.height,
          ),
        );

  final Map<RoleId, CastMember> _cast;
  final List<Scene> _scenes;
  final TheaterImages _images;

  /// Longest side a backdrop drawing is decoded at (pixels); larger drawings are scaled down.
  static const int maxDrawingSide = 2048;

  /// How long (game time) a scene waits for its scenery images before it plays with paper for the
  /// missing ones.
  static const Duration sceneImageWait = Duration(milliseconds: 1500);

  /// The caption on screen; null = none. Disposed by the screen that owns the game.
  final ValueNotifier<Caption?> caption = ValueNotifier(null);

  /// The speaking figure's head point in stage units (top centre of its bounds), updated every
  /// frame while a role on stage speaks; null otherwise. Disposed by the screen that owns the game.
  final ValueNotifier<Offset?> speakerHead = ValueNotifier(null);

  SpeakerCueStyle _cueStyle;
  bool _reduceMotion = false;

  /// The speaker cue style; a change applies at once to the line on screen (the settings preview).
  SpeakerCueStyle get cueStyle => _cueStyle;
  set cueStyle(SpeakerCueStyle style) {
    if (style == _cueStyle) return;
    _cueStyle = style;
    _restartCue();
  }

  /// Whether the platform asks for reduced motion: moving cues are shown as glow.
  bool get reduceMotion => _reduceMotion;
  set reduceMotion(bool reduce) {
    if (reduce == _reduceMotion) return;
    _reduceMotion = reduce;
    _restartCue();
  }

  /// The cue style actually shown (reduced motion applied).
  SpeakerCueStyle get shownCueStyle =>
      _cueStyle.shown(reduceMotion: _reduceMotion);

  /// The line being spoken: its role (null = narrator) and the cue style shown; null when no line
  /// plays.
  ({RoleId? role, SpeakerCueStyle style})? get speakerCue {
    final current = caption.value;
    return current == null ? null : (role: current.role, style: shownCueStyle);
  }

  /// The narrator's vignette.
  final StageVignette vignette = StageVignette(priority: 50);

  final Map<FigureRef, Sprite?> _sprites = {};

  /// How each figure's sprite is drawn, as the image port reported it (small; kept for the
  /// stage's lifetime, also for scenery figures whose images come and go).
  final Map<FigureRef, SpriteOrientation> _orientations = {};
  late final SceneDrawings _drawings = SceneDrawings(_decodeScenery);
  final Map<RoleId, FigureComponent> _onStage = {};
  final PositionComponent _scenery = PositionComponent(priority: -1);
  final List<BackdropComponent> _views = [];
  final CurtainComponent _curtain = CurtainComponent(priority: 100);
  final RectangleComponent _veil = RectangleComponent(
    size: Vector2(StageGeometry.width, StageGeometry.height),
    paint: Paint()..color = Color(Fill.paper.argb).withValues(alpha: 0),
    priority: 101,
  );
  Scene? _scene;
  int? _sceneIndex;
  StageActivity _activity = StageActivity.idle;
  double _progress = 0;
  bool Function()? _pauseTest;
  var _removed = false;
  Completer<void>? _paused;

  /// The figures on stage, by role.
  Map<RoleId, FigureComponent> get figures => Map.unmodifiable(_onStage);

  /// The mounted backdrop views, back to front (one when no pan or travel moves the scenery).
  List<BackdropComponent> get views => List.unmodifiable(_views);

  /// The scenery images held now (decoded or decoding).
  @visibleForTesting
  Set<SceneryImage> get heldSceneryImages => _drawings.held;

  /// How far the curtain is closed, 0..1.
  double get curtainClosed => _curtain.closed;

  /// Opacity of the paper veil of a fade, 0..1.
  double get veilOpacity => _veil.paint.color.a;

  /// What the stage is busy with, and how far along it is (linear time, 0..1).
  StageActivity get activity => _activity;
  double get activityProgress => _progress;

  /// The index of the scene last begun; null before the first.
  int? get sceneIndex => _sceneIndex;

  @override
  Future<void> onLoad() async {
    camera.viewfinder.anchor = Anchor.topLeft;
    world.addAll([_scenery, vignette, _curtain, _veil]);
    // The cast sprites and the first scene's images before the show starts; the second scene's
    // images are decoded while the first one plays.
    final first = _sceneryOf(_scenes.firstOrNull);
    _drawings.request(first);
    await Future.wait([
      for (final figure in {for (final member in _cast.values) member.figure})
        _loadSprite(() => _figureBytes(figure))
            .then((sprite) => _keep(sprite, () => _sprites[figure] = sprite)),
      _drawings.ready(first),
    ]);
    if (_scenes.isNotEmpty) _drawings.request(_sceneryOf(_sceneAfter(0)));
    _setViews([_view(Backdrop.paper)]);
  }

  /// The scenery images [scene] shows: its backdrop's and its travel tile's (drawings, and canvas
  /// item figures that are not cast sprites).
  Set<SceneryImage> _sceneryOf(Scene? scene) {
    if (scene == null) return const {};
    final cast = {for (final member in _cast.values) member.figure};
    return {
      for (final backdrop in [
        scene.backdrop,
        if (scene.travel case final travel?) travel.tile,
      ])
        ...switch (backdrop) {
          ImageBackdrop(:final drawing) => [drawingImage(drawing)],
          CanvasBackdrop(:final items) => [
              for (final item in items)
                if (!cast.contains(item.figure)) figureImage(item.figure),
            ],
        },
    };
  }

  /// The scene after [index]; after the last one the first (a replay starts there).
  Scene? _sceneAfter(int index) =>
      _scenes.isEmpty ? null : _scenes[(index + 1) % _scenes.length];

  Future<Sprite?> _decodeScenery(SceneryImage image) => image.drawing
      ? _loadSprite(() => _images.drawing(DrawingRef(image.id)),
          maxSide: maxDrawingSide)
      : _loadSprite(() => _figureBytes(FigureRef(image.id)));

  /// The sprite bytes of [figure]; notes its orientation.
  Future<Uint8List?> _figureBytes(FigureRef figure) async {
    final image = await _images.figure(figure);
    if (image != null) _orientations[figure] = image.orientation;
    return image?.bytes;
  }

  /// How [figure]'s decoded [sprite] is drawn; a placeholder (no sprite) looks right.
  SpriteOrientation _orientationOf(FigureRef figure, Sprite? sprite) =>
      sprite == null
          ? SpriteOrientation.sideRight
          : _orientations[figure] ?? SpriteOrientation.sideRight;

  /// Completes when [images] are decoded, or after [sceneImageWait] of game time.
  Future<void> _awaitScenery(Set<SceneryImage> images) {
    final timeout = Completer<void>();
    final timer = TimerComponent(
      period: sceneImageWait.inMicroseconds / Duration.microsecondsPerSecond,
      removeOnFinish: true,
      onTick: timeout.complete,
    );
    add(timer);
    return Future.any([_drawings.ready(images), timeout.future])
        .whenComplete(timer.removeFromParent);
  }

  @override
  void updateTree(double dt) {
    // Views removed in the last frame have left the tree now: their released images can go.
    processLifecycleEvents();
    _drawings.flushReleased();
    super.updateTree(dt);
    _updateSpeakerHead();
    _checkPause();
  }

  void _updateSpeakerHead() {
    final role = caption.value?.role;
    final figure = role == null ? null : _onStage[role];
    final head = figure == null || !figure.isMounted ? null : figure.headPoint;
    _setSpeakerHead(head == null ? null : Offset(head.x, head.y));
  }

  /// Whether a write of [speakerHead] waits for the end of the frame ([_setSpeakerHead]).
  bool _headDeferred = false;
  Offset? _deferredHead;

  /// Writes [speakerHead], but never during the build phase: Flame's `GameWidget` runs
  /// `update(0)` inside its `LayoutBuilder` whenever it is rebuilt or resized (a screen's
  /// `setState`, the system bars going away). Notifying the caption overlay then would rebuild
  /// a widget outside that builder during build ("setState() or markNeedsBuild() called during
  /// build", the speaker-cue flake). Such a write happens right after the frame instead; the
  /// latest value wins.
  void _setSpeakerHead(Offset? head) {
    // Without a widget (a game driven by tests) there is no build phase.
    if (!isAttached ||
        SchedulerBinding.instance.schedulerPhase !=
            SchedulerPhase.persistentCallbacks) {
      _headDeferred = false;
      speakerHead.value = head;
      return;
    }
    _deferredHead = head;
    if (_headDeferred) return;
    _headDeferred = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      // A tick may have written a newer value meanwhile (it cleared the flag), and a removed
      // stage's notifier may be disposed already.
      if (!_headDeferred || _removed) return;
      _headDeferred = false;
      speakerHead.value = _deferredHead;
    });
  }

  /// Stores a decoded [sprite] through [store], unless the stage was removed meanwhile: then its
  /// image is released at once (a close during loading must not leak decoded images).
  void _keep(Sprite? sprite, void Function() store) {
    if (_removed) {
      sprite?.image.dispose();
    } else {
      store();
    }
  }

  /// Decodes the image [bytes] gives, at most [maxSide] pixels on its longer side.
  Future<Sprite?> _loadSprite(Future<Uint8List?> Function() bytes,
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
      final factor = math.min(
          1.0, maxSide / math.max(descriptor.width, descriptor.height));
      codec = await descriptor.instantiateCodec(
        targetWidth: math.max(1, (descriptor.width * factor).round()),
        targetHeight: math.max(1, (descriptor.height * factor).round()),
      );
      return Sprite((await codec.getNextFrame()).image);
    } on Object {
      return null; // A missing or broken image shows the placeholder (or plain paper).
    } finally {
      codec?.dispose();
      descriptor?.dispose();
    }
  }

  @override
  Future<void> beginScene(int index, Scene scene) {
    final images = _sceneryOf(scene);
    _drawings.request(images);
    // Synchronous when the images are ready: the transition starts in this call.
    if (_drawings.isReady(images)) return _playScene(index, scene, images);
    return _awaitScenery(images).then((_) => _playScene(index, scene, images));
  }

  Future<void> _playScene(
      int index, Scene scene, Set<SceneryImage> images) async {
    _scene = scene;
    _sceneIndex = index;
    await _transition(scene);
    // The old scene's views are gone: keep this scene's images and decode the next one's.
    final next = _sceneryOf(index < _scenes.length ? _sceneAfter(index) : null);
    _drawings
      ..retain({...images, ...next})
      ..request(next);
  }

  Future<void> _transition(Scene scene) async {
    switch (scene.transition) {
      case Cut():
        _switchTo(scene);
        _setActivity(StageActivity.idle, 0);
      case Fade(:final duration):
        var switched = false;
        await _run(StageActivity.fade, duration, (t) {
          if (!switched && t >= 0.5) {
            switched = true;
            _switchTo(scene);
          }
          final opacity = t < 0.5 ? t * 2 : (1 - t) * 2;
          _veil.paint.color =
              Color(Fill.paper.argb).withValues(alpha: opacity.clamp(0, 1));
        });
      case Curtain(:final duration):
        var switched = false;
        await _run(StageActivity.curtain, duration, (t) {
          if (!switched && t >= 0.5) {
            switched = true;
            _switchTo(scene);
          }
          _curtain.closed = Curves.easeInOut
              .transform((t < 0.5 ? t * 2 : (1 - t) * 2).clamp(0, 1));
        });
      case Pan(:final toward, :final duration):
        await _pan(scene, toward, duration);
    }
  }

  /// The backdrop a scene opens on: its travel's tile, else its own backdrop.
  static Backdrop _opening(Scene scene) => scene.travel?.tile ?? scene.backdrop;

  /// Cuts to [scene]: its opening backdrop and its `onStage` roles, at once.
  void _switchTo(Scene scene) {
    for (final figure in _onStage.values) {
      figure.removeFromParent();
    }
    _onStage.clear();
    _setViews([_view(_opening(scene))]);
    for (final placement in scene.onStage) {
      _place(placement.role, StageGeometry.position(placement.at),
          placement.facing);
    }
  }

  /// The camera moves [toward] a side: the old view slides out to the other side while the new
  /// view slides in; roles in both scenes glide from their old screen position to their new
  /// placement (facing switched at the start, size factor back to 1).
  Future<void> _pan(Scene scene, StageSide toward, Duration duration) {
    final dir = toward == StageSide.right ? 1.0 : -1.0;
    const width = StageGeometry.width;
    final oldViews = [..._views];
    final oldX = [for (final view in oldViews) view.position.x];
    final newView = _view(_opening(scene))..position.x = dir * width;
    _views.add(newView);
    _scenery.add(newView);

    final placements = {
      for (final placement in scene.onStage) placement.role: placement
    };
    final leaving = <FigureComponent, double>{};
    final carried =
        <FigureComponent, ({Vector2 from, Vector2 to, double size})>{};
    for (final MapEntry(key: role, value: figure) in _onStage.entries) {
      final placement = placements[role];
      if (placement == null) {
        leaving[figure] = figure.position.x;
      } else {
        figure.face(placement.facing);
        carried[figure] = (
          from: figure.position.clone(),
          to: StageGeometry.position(placement.at),
          size: figure.sizeFactor,
        );
      }
    }
    _onStage.removeWhere((role, _) => !placements.containsKey(role));
    // Figures leaving with the old view drop their part of the cue; a leaving speaker ends it.
    for (final figure in leaving.keys) {
      figure
        ..endCue()
        ..setDimmed(false);
    }
    _speakerLeft();
    final arriving = <FigureComponent, double>{};
    for (final placement in scene.onStage) {
      if (_onStage.containsKey(placement.role)) continue;
      final foot = StageGeometry.position(placement.at);
      final figure = _place(placement.role, foot, placement.facing);
      figure.position.x = foot.x + dir * width;
      arriving[figure] = foot.x;
    }

    return _run(StageActivity.pan, duration, (t) {
      final eased = Curves.easeInOut.transform(t);
      final shift = -dir * width * eased;
      for (final (i, view) in oldViews.indexed) {
        view.position.x = oldX[i] + shift;
      }
      newView.position.x = dir * width + shift;
      leaving.forEach((figure, x) => figure.position.x = x + shift);
      arriving
          .forEach((figure, x) => figure.position.x = x + dir * width + shift);
      carried.forEach((figure, glide) {
        figure.position.setFrom(glide.from + (glide.to - glide.from) * eased);
        final size = glide.size + (1 - glide.size) * eased;
        figure.scale.setValues(size, size);
      });
      if (t >= 1) {
        for (final view in oldViews) {
          view.removeFromParent();
          _views.remove(view);
        }
        for (final figure in leaving.keys) {
          figure.removeFromParent();
        }
        newView.position.x = 0;
      }
    });
  }

  /// Scrolls a strip of the travel's tile repeats followed by the scene's backdrop, so the roles
  /// appear to move toward the travel's side; ends with the backdrop exactly in view. Roles keep
  /// their screen positions.
  @override
  Future<void> scroll(Travel travel) {
    final dir = travel.toward == StageSide.right ? 1.0 : -1.0;
    const width = StageGeometry.width;
    final screens = math.max(0, travel.screens);
    // The strip: `screens` tiles, then the backdrop. A view is built and mounted only when it comes
    // into sight (or is next to come), and unmounted once it has scrolled out.
    final strip = List<BackdropComponent?>.filled(screens + 1, null);
    BackdropComponent viewAt(int i) => strip[i] ??=
        _view(i < screens ? travel.tile : _scene?.backdrop ?? Backdrop.paper)
          ..position.x = dir * i * width;
    void show(double scrolled) {
      final inSight = [
        for (var i = 0; i <= screens; i++)
          if ((i * width - scrolled).abs() < width - 1e-6) i,
      ];
      final shown = {
        ...inSight,
        if (inSight.isNotEmpty && inSight.last < screens) inSight.last + 1,
      };
      for (final view in _views) {
        if (!shown.any((i) => identical(strip[i], view))) {
          view.removeFromParent();
        }
      }
      _views
        ..clear()
        ..addAll([for (final i in shown.toList()..sort()) viewAt(i)]);
      for (final view in _views) {
        if (view.parent == null) _scenery.add(view);
      }
    }

    _setViews(const []);
    return _run(StageActivity.travel, travel.duration, (t) {
      final scrolled = screens * width * t;
      show(scrolled);
      _scenery.position.x = -dir * scrolled;
      if (t >= 1) {
        _views.single.position.x = 0;
        _scenery.position.x = 0;
      }
    });
  }

  /// Runs a visual of [activity] over [duration] on the game clock; [onProgress] gets the linear
  /// progress 0..1 (exactly 1 at the end; at once for a zero duration).
  Future<void> _run(StageActivity activity, Duration duration,
      void Function(double t) onProgress) {
    if (duration <= Duration.zero) {
      onProgress(1);
      _setActivity(StageActivity.idle, 0);
      return Future.value();
    }
    onProgress(0);
    _setActivity(activity, 0);
    final tween = StageTween(
      seconds: duration.inMicroseconds / Duration.microsecondsPerSecond,
      onProgress: (t) {
        onProgress(t);
        // Report the last frame too, so a pause test on the progress can't miss a short visual.
        _setActivity(activity, t);
        if (t >= 1) _setActivity(StageActivity.idle, 0);
      },
    );
    add(tween);
    return tween.done;
  }

  void _setActivity(StageActivity activity, double progress) {
    _activity = activity;
    _progress = progress;
    _checkPause();
  }

  void _checkPause() {
    final test = _pauseTest;
    if (test != null && test()) {
      _pauseTest = null;
      pauseEngine();
      _paused?.complete();
    }
  }

  /// Pauses the engine as soon as [test] holds after an activity update or a frame (for
  /// screenshots of a moment mid-transition or mid-line); the Future completes then. The caller resumes the engine. A new call
  /// replaces a pending one, whose Future then fails with a [StateError]. For tests (through
  /// `TheaterProbe`).
  Future<void> pauseWhen(bool Function() test) {
    final pending = _paused;
    if (_pauseTest != null && pending != null && !pending.isCompleted) {
      pending.completeError(StateError('pauseWhen replaced'));
    }
    _pauseTest = test;
    final paused = _paused = Completer<void>();
    return paused.future;
  }

  void _setViews(List<BackdropComponent> views) {
    for (final view in _views) {
      view.removeFromParent();
    }
    _views
      ..clear()
      ..addAll(views);
    _scenery
      ..position.x = 0
      ..addAll(views);
  }

  BackdropComponent _view(Backdrop backdrop) => BackdropComponent(
        backdrop: backdrop,
        figureSprite: (figure) =>
            _sprites[figure] ?? _drawings.sprite(figureImage(figure)),
        figureOrientation: (figure) =>
            _orientations[figure] ?? SpriteOrientation.sideRight,
        drawingSprite: (drawing) => _drawings.sprite(drawingImage(drawing)),
      );

  @override
  Future<void> animate(TimelineStep step) {
    switch (step) {
      case EnterStep(:final role, :final to, :final from, :final duration):
        final target = StageGeometry.position(to);
        _onStage.remove(role)?.removeFromParent();
        final figure =
            _place(role, target, enterFacing(_orientationFor(role), from));
        figure.position.x = _offstageX(figure, from);
        return figure.walkTo(target, duration);
      case ExitStep(:final role, :final toward, :final duration):
        final figure = _onStage[role];
        if (figure == null) return wait(duration);
        final target = Vector2(_offstageX(figure, toward), figure.position.y);
        return figure.walkTo(target, duration).then((_) {
          if (identical(_onStage[role], figure)) _onStage.remove(role);
          figure.removeFromParent();
          _speakerLeft();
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
    _removed = true;
    // Release the decoded sprites (native memory) when the stage goes away.
    for (final sprite in _sprites.values) {
      sprite?.image.dispose();
    }
    _sprites.clear();
    _drawings.close();
    super.onRemove();
  }

  @override
  void showCaption(Caption caption) {
    this.caption.value = caption;
    _restartCue();
  }

  @override
  void clearCaption() {
    caption.value = null;
    _endCue();
  }

  /// Ends any cue and starts the one for the caption on screen, if any.
  void _restartCue() {
    _endCue();
    final current = caption.value;
    if (current == null) return;
    final style = shownCueStyle;
    final role = current.role;
    if (role == null) {
      vignette.show(style.narratorVignette);
      return;
    }
    // A role that is not on stage gets no figure cue (and no spotlight).
    final speaker = _onStage[role];
    if (speaker == null) return;
    speaker.startCue(style);
    if (style == SpeakerCueStyle.spotlight) {
      for (final figure in _onStage.values) {
        if (!identical(figure, speaker)) figure.setDimmed(true);
      }
    }
  }

  void _endCue() {
    for (final figure in _onStage.values) {
      figure
        ..endCue()
        ..setDimmed(false);
    }
    vignette.show(false);
  }

  /// After a role left the stage: if it is the one speaking, its cue ends (a spotlight no longer
  /// dims the others; the narrator's rule doesn't apply to a role).
  void _speakerLeft() {
    final speaker = caption.value?.role;
    if (speaker != null && !_onStage.containsKey(speaker)) _restartCue();
  }

  /// Gives a figure placed while a line plays its part of the cue (the speaker entering during
  /// its own line, or another figure entering under a spotlight).
  void _cueNewFigure(RoleId role, FigureComponent figure) {
    final current = caption.value;
    final speaker = current?.role;
    if (current == null || speaker == null) return;
    final style = shownCueStyle;
    if (role == speaker) {
      // The whole cue now has a figure: the speaker's own part and the spotlight on the others.
      _restartCue();
    } else if (style == SpeakerCueStyle.spotlight &&
        _onStage.containsKey(speaker)) {
      figure.setDimmed(true);
    }
  }

  /// How the sprite [role] is played with is drawn.
  SpriteOrientation _orientationFor(RoleId role) {
    final figureRef = _cast[role]?.figure ?? FigureRef(role.value);
    return _orientationOf(figureRef, _sprites[figureRef]);
  }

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
      orientation: _orientationOf(figureRef, sprite),
      art: size,
      artComponent: art,
      position: foot.clone(),
    );
    _onStage[role] = figure;
    world.add(figure);
    _cueNewFigure(role, figure);
    return figure;
  }

  /// The x of a foot point just outside the stage on [side], so the whole figure is hidden.
  double _offstageX(FigureComponent figure, StageSide side) {
    final half = figure.currentWidth / 2 + 8;
    return side == StageSide.left ? -half : StageGeometry.width + half;
  }
}
