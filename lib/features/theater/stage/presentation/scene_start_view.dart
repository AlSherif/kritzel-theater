// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/stories/stories_model.dart';
import 'package:material_ui/material_ui.dart';

import '../../effects/effects.dart';
import '../../looks/looks.dart' show LookCatalog, lookCatalogProvider;
import '../data/stage_preferences.dart';
import '../domain/stage_style.dart';
import '../domain/theater_images.dart';
import 'theater_game.dart';

/// A scene's start as the show draws it (plan manual-adjustment, Decision 1; ADR-0023): the
/// theater's own stage ([TheaterGame], the 16:9 box of 1600 × 900 units, the figure base
/// height, the display rule) shows [scene]'s backdrop with its [Scene.onStage] roles at their
/// start place, size and figure, as its first frame after a cut. A travel scene shows the stage
/// once the travel has ended (its own backdrop, every placement). The stage stands still: it
/// draws a frame only when something changes.
///
/// The scene's look plays as in the show (plan editor-scene-looks): the colours of the scene's
/// time, season, weather and the story's [look] and [mood], the drawn lights' glows, the sky
/// bodies by time and the time's light, and the weather's streams as their first frame, inside
/// the stage opening (plan lights-quick-wins: black beside the picture; a dragged role stays in
/// the picture). It reads the theater's look definitions (`lookCatalogProvider`; unreadable: the
/// neutral looks, reported) and the family's stage settings "Weather looks" and "Effects look"
/// before its first frame, so it never shows the scene without its look first. It plays within
/// the limits of the story's [audience] ([limitsFor], as the show: a `little` story's scary
/// variants and an unknown audience's play gentle, the others as written; review G1, ADR-0039). Not shown: the
/// scene's look steps, the speaker's light, thunder flashes and the opening's cover.
///
/// It never edits the script: a tap reports the role under the finger ([onTap], null for none);
/// dragging a role reports its new start place ([onMove], the foot line in stage shares) and
/// pinching reports its new start size ([onScale], clamped to the script's range). A pinch that
/// doesn't start on a role sizes the [selected] one. The parent answers with the scene as
/// edited; if it keeps the scene as it was (a refused edit), the figure goes back.
///
/// [scene]'s backdrop is shown as given: a [ScreenBackdrop] must be resolved by `stories` first
/// (unresolved, it shows paper, as in the show).
class SceneStartView extends ConsumerStatefulWidget {
  const SceneStartView({
    super.key,
    required this.cast,
    required this.scene,
    required this.images,
    required this.audience,
    this.look = StoryLook.plain,
    this.mood = StoryMood.cheerful,
    this.style = StoryStyle.paper,
    this.weatherLooks,
    this.effectsLook,
    this.selected,
    this.onTap,
    this.onMove,
    this.onScale,
  });

  /// The story's cast (figures and names; a missing sprite shows a placeholder with the name).
  final List<CastMember> cast;
  final Scene scene;
  final TheaterImages images;

  /// Who the story was written for (plan audience-setting); no default, so a caller can't play
  /// a little ones' story as written by leaving it out (review G1).
  final StoryAudience audience;

  /// The story's look, mood and effects style (the scene's own look is [scene]'s).
  final StoryLook look;
  final StoryMood mood;
  final StoryStyle style;

  /// The stage settings "Weather looks" and "Effects look"; null: the family's (tests set them).
  final WeatherLooks? weatherLooks;
  final EffectsLook? effectsLook;

  /// The role marked as chosen; null = none.
  final RoleId? selected;
  final ValueChanged<RoleId?>? onTap;
  final void Function(RoleId role, StagePoint at)? onMove;
  final void Function(RoleId role, double scale)? onScale;

  /// The smallest touch target of a role, in logical pixels (a tiny figure stays draggable).
  static const minTarget = 48.0;

  @override
  ConsumerState<SceneStartView> createState() => _SceneStartViewState();
}

/// What the stage reads before its first frame: the look definitions and the stage settings.
typedef _Settings = ({
  LookCatalog catalog,
  WeatherLooks weatherLooks,
  EffectsLook effectsLook
});

/// A gesture on a role: where it started and how many fingers took part.
typedef _Gesture = ({
  RoleId role,
  Offset focal,
  double x,
  double y,
  double scale,
  _Start start,
});

class _SceneStartViewState extends ConsumerState<SceneStartView> {
  late TheaterGame _game;
  late final Future<_Settings> _settings = _readSettings();
  late Set<FigureRef> _figures;
  var _ready = false;
  _Gesture? _gesture;
  var _pointers = 0;

  /// The fingers on the view now, where they are; where the first one touched it (a drag counts
  /// from there, not from where the gesture was recognised) and how far apart the first two were
  /// when the second touched (a pinch sizes by the fingers' spread from there).
  final _points = <int, Offset>{};
  Offset? _downAt;
  double? _startSpan;

  /// Whether a gesture already started since the first finger touched: a later start (a finger
  /// added or lifted) counts from where the fingers are, not from [_downAt].
  var _restarted = false;

  double? get _span {
    if (_points.length < 2) return null;
    final [a, b, ...] = _points.values.toList();
    return (a - b).distance;
  }

  void _pointerDown(PointerDownEvent event) {
    if (_points.isEmpty) {
      _downAt = event.localPosition;
      _restarted = false;
    }
    _points[event.pointer] = event.localPosition;
    if (_points.length == 2) _startSpan = _span;
  }

  void _pointerMove(PointerMoveEvent event) {
    if (_points.containsKey(event.pointer)) {
      _points[event.pointer] = event.localPosition;
    }
  }

  var _disposed = false;

  @override
  void initState() {
    super.initState();
    _build();
  }

  /// The look definitions (the empty catalog when they can't be read; the error is reported)
  /// and the stage settings (constructor overrides first).
  Future<_Settings> _readSettings() async {
    // Asked before the first await: the view may be gone once the preferences are read.
    final definitions = ref.read(lookCatalogProvider.future);
    final preferences = StagePreferences();
    final weatherLooks =
        widget.weatherLooks ?? await preferences.weatherLooks();
    final effectsLook = widget.effectsLook ?? await preferences.effectsLook();
    LookCatalog catalog;
    try {
      catalog = await definitions;
    } on Object catch (error, stack) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'theater',
        context: ErrorDescription('while reading the look definitions'),
      ));
      catalog = LookCatalog.empty();
    }
    return (
      catalog: catalog,
      weatherLooks: weatherLooks,
      effectsLook: effectsLook
    );
  }

  /// The figures the stage decodes before it shows anything (cast and scene figures).
  Set<FigureRef> _figuresOf(SceneStartView view) => {
        for (final member in view.cast) member.figure,
        for (final placement in view.scene.onStage)
          if (placement.figure case final figure?) figure,
      };

  void _build() {
    _figures = _figuresOf(widget);
    _ready = false;
    final start = _Start.of(widget.scene);
    final game = _game = TheaterGame(
      cast: widget.cast,
      scenes: [start.scene],
      images: widget.images,
      look: widget.look,
      mood: widget.mood,
      style: widget.style,
    )..paused = true;
    unawaited(Future.wait([game.loaded, _settings]).then((_) async {
      if (_disposed || !identical(game, _game)) return;
      final settings = await _settings;
      await game.useStyle(settings.effectsLook.styleFor(widget.style));
      if (_disposed || !identical(game, _game)) return;
      game.useLooks(settings.catalog,
          weatherLooks: settings.weatherLooks.on,
          limits: limitsFor(widget.audience));
      // The scene may have changed while the stage loaded.
      await _begin(_Start.of(widget.scene));
      if (_disposed || !identical(game, _game)) return;
      setState(() => _ready = true);
      // The grade's shader loads beside the stage: draw once more when it is there, so the
      // still view doesn't keep the grade's flat fallback.
      await loadGradeShader();
      await Future<void>.delayed(Duration.zero);
      if (!_disposed && identical(game, _game)) _step();
    }));
  }

  /// Shows [start] on the stage and draws a frame.
  Future<void> _begin(_Start start) async {
    final game = _game;
    await game.beginScene(0, start.scene);
    if (_disposed || !identical(game, _game)) return;
    _step();
  }

  /// Draws one frame of the still stage (new figures are mounted first). Right after loading
  /// the game widget attaches the stage only with its next frame (a paused stage steps only
  /// when attached): the frame is drawn then, so the look shows from the start.
  void _step([int waited = 0]) {
    final game = _game;
    if (!game.isAttached) {
      if (waited >= 10 || !mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_disposed && identical(game, _game)) _step(waited + 1);
      });
      setState(() {});
      return;
    }
    game
      ..stepEngine(stepTime: 0)
      ..stepEngine(stepTime: 0);
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(SceneStartView old) {
    super.didUpdateWidget(old);
    if (!_sameCast(old.cast, widget.cast) ||
        !_sameSet(_figuresOf(widget), _figures) ||
        !identical(old.images, widget.images) ||
        old.look != widget.look ||
        old.mood != widget.mood ||
        old.style != widget.style ||
        old.audience != widget.audience) {
      _dispose(_game);
      _gesture = null;
      _build();
    } else if (!_Start.of(old.scene).same(_Start.of(widget.scene))) {
      // A gesture whose fingers are still down goes on (its first part may have been applied
      // when a finger was added or lifted: the new start is where the figure is).
      if (_points.isEmpty) _gesture = null;
      if (_ready) unawaited(_begin(_Start.of(widget.scene)));
    }
  }

  static bool _sameCast(List<CastMember> a, List<CastMember> b) =>
      a.length == b.length &&
      Iterable.generate(a.length).every((i) =>
          a[i].id == b[i].id &&
          a[i].name == b[i].name &&
          a[i].figure == b[i].figure);

  static bool _sameSet<T>(Set<T> a, Set<T> b) =>
      a.length == b.length && a.containsAll(b);

  void _dispose(TheaterGame game) {
    game.caption.dispose();
    game.speakerHead.dispose();
  }

  @override
  void dispose() {
    _disposed = true;
    _dispose(_game);
    super.dispose();
  }

  /// Stage units per logical pixel for a view [width] wide.
  static double _units(double width) => StageGeometry.width / width;

  /// [role]'s touch area in the view's pixels (its bounds, at least [SceneStartView.minTarget]).
  Rect? _target(RoleId role, double width) {
    final figure = _game.figures[role];
    if (figure == null) return null;
    final b = figure.stageBounds;
    final px = 1 / _units(width);
    final rect =
        Rect.fromLTRB(b.left * px, b.top * px, b.right * px, b.bottom * px);
    final w = math.max(rect.width, SceneStartView.minTarget);
    final h = math.max(rect.height, SceneStartView.minTarget);
    return Rect.fromCenter(center: rect.center, width: w, height: h);
  }

  /// The role under [point] (the front-most), or null.
  RoleId? _roleAt(Offset point, double width) {
    for (final role in _game.figures.keys.toList().reversed) {
      if (_target(role, width)?.contains(point) ?? false) return role;
    }
    return null;
  }

  void _start(ScaleStartDetails details, double width) {
    if (!_ready) return;
    final pinch = details.pointerCount >= 2;
    final at = !pinch && !_restarted
        ? _downAt ?? details.localFocalPoint
        : details.localFocalPoint;
    _restarted = true;
    final hit = _roleAt(at, width);
    // Only a pinch beside the figures sizes the chosen role; a drag beside them does nothing.
    final role = hit ?? (pinch ? widget.selected : null);
    final figure = role == null ? null : _game.figures[role];
    if (role == null || figure == null) return;
    _pointers = details.pointerCount;
    _gesture = (
      role: role,
      focal: at,
      x: figure.position.x,
      y: figure.position.y,
      scale: figure.sizeFactor,
      start: _Start.of(widget.scene),
    );
    if (hit != null && hit != widget.selected) widget.onTap?.call(hit);
  }

  void _update(ScaleUpdateDetails details, double width) {
    final gesture = _gesture;
    final figure = gesture == null ? null : _game.figures[gesture.role];
    if (gesture == null || figure == null) return;
    _pointers = math.max(_pointers, details.pointerCount);
    if (_pointers >= 2) {
      // A pinch sizes the figure about its foot point; it stays where it stands.
      final span = _span, startSpan = _startSpan;
      final spread = span != null && startSpan != null && startSpan > 0
          ? span / startSpan
          : details.scale;
      // Within the script's range and the stage's limits (plan figure-balancing): the size
      // the show plays.
      final scale = FigureHeightLimits.sizeFactor(
              (gesture.scale * spread)
                  .clamp(ScriptLimits.minScale, ScriptLimits.maxScale),
              baseShare: StageGeometry.figureHeight / StageGeometry.height)
          .toDouble();
      figure
        ..position.setValues(gesture.x, gesture.y)
        ..scale.setValues(scale, scale);
    } else {
      final moved = (details.localFocalPoint - gesture.focal) * _units(width);
      // On the stage, and inside the picture with its whole size: a figure can't be dropped
      // beside it, where the black frame would hide it (plan lights-quick-wins; plan
      // lighting-part, P4).
      figure.position.setFrom(_game.restAt(
          StagePoint(
            (gesture.x + moved.dx).clamp(0, StageGeometry.width) /
                StageGeometry.width,
            (gesture.y + moved.dy).clamp(0, StageGeometry.height) /
                StageGeometry.height,
          ),
          figure: figure));
    }
    _step();
  }

  void _end() {
    final gesture = _gesture;
    _gesture = null;
    final figure = gesture == null ? null : _game.figures[gesture.role];
    if (gesture == null || figure == null) return;
    if (_pointers >= 2) {
      final scale = _round(figure.sizeFactor, 100);
      if (scale != _round(gesture.scale, 100)) {
        widget.onScale?.call(gesture.role, scale);
      }
    } else if (figure.position.x != gesture.x ||
        figure.position.y != gesture.y) {
      widget.onMove?.call(
          gesture.role,
          StagePoint(_round(figure.position.x / StageGeometry.width, 1000),
              _round(figure.position.y / StageGeometry.height, 1000)));
    }
    // A refused edit leaves the scene as it was: the figure goes back after the frame the
    // parent rebuilt in.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_disposed || _gesture != null) return;
      final now = _Start.of(widget.scene);
      if (now.same(gesture.start)) unawaited(_begin(now));
    });
  }

  static double _round(double value, int steps) =>
      (value * steps).round() / steps;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      key: const ValueKey('sceneStartView'),
      aspectRatio: StageGeometry.aspectRatio,
      child: ClipRect(
        child: LayoutBuilder(builder: (context, constraints) {
          final width = constraints.maxWidth;
          final selected = widget.selected;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) {
              if (_ready) {
                widget.onTap?.call(_roleAt(details.localPosition, width));
              }
            },
            onScaleStart: (details) => _start(details, width),
            onScaleUpdate: (details) => _update(details, width),
            onScaleEnd: (_) => _end(),
            // Inside the detector, so it sees each finger's event before the gesture does.
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: _pointerDown,
              onPointerMove: _pointerMove,
              onPointerUp: (event) => _points.remove(event.pointer),
              onPointerCancel: (event) => _points.remove(event.pointer),
              child: Stack(fit: StackFit.expand, children: [
                GameWidget(key: ObjectKey(_game), game: _game),
                if (_ready)
                  for (final role in _game.figures.keys)
                    if (_target(role, width) case final target?)
                      Positioned.fromRect(
                        key: ValueKey('sceneStartRole-${role.value}'),
                        rect: target,
                        child: IgnorePointer(
                          child: role == selected
                              ? DecoratedBox(
                                  key: const ValueKey('sceneStartSelected'),
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                        color: const Color(0xFFFFB300),
                                        width: 3),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                )
                              : const SizedBox.expand(),
                        ),
                      ),
              ]),
            ),
          );
        }),
      ),
    );
  }
}

/// A scene's start as the stage shows it: a cut to its backdrop with its look and placements (no
/// travel, no steps), and a value comparison of two starts.
final class _Start {
  _Start._(this.scene);

  factory _Start.of(Scene scene) => _Start._(Scene(
        id: scene.id,
        transition: const Cut(),
        backdrop: scene.backdrop,
        look: scene.look,
        onStage: scene.onStage,
      ));

  final Scene scene;

  bool same(_Start other) {
    final a = scene.onStage, b = other.scene.onStage;
    if (!_sameBackdrop(scene.backdrop, other.scene.backdrop) ||
        scene.look != other.scene.look ||
        a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      final p = a[i], q = b[i];
      if (p.role != q.role ||
          p.at.x != q.at.x ||
          p.at.y != q.at.y ||
          p.scale != q.scale ||
          p.facing != q.facing ||
          p.figure != q.figure) {
        return false;
      }
    }
    return true;
  }

  static bool _sameBackdrop(Backdrop a, Backdrop b) =>
      identical(a, b) ||
      switch ((a, b)) {
        (ImageBackdrop(drawing: final x), ImageBackdrop(drawing: final y)) =>
          x == y,
        (ScreenBackdrop(screen: final x), ScreenBackdrop(screen: final y)) =>
          x == y,
        (
          CanvasBackdrop(fill: SolidFill(argb: final x), items: final i),
          CanvasBackdrop(fill: SolidFill(argb: final y), items: final j)
        ) =>
          x == y && i.isEmpty && j.isEmpty,
        _ => false,
      };
}
