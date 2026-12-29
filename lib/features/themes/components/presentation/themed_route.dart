// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart' show HorizontalDragGestureRecognizer;
import 'package:flutter/services.dart' show PredictiveBackEvent;
import 'package:material_ui/material_ui.dart';

import '../../definitions/definitions.dart';
import 'look_sounds.dart';
import 'parts.dart';

// How one screen changes to the next (plan motion-and-sound, T2; design system sections 3 and
// 6): Zeichenblock lays the new sheet on and tears it off upwards on leaving, Bilderbuch
// turns a page from a tab or the page's corner, Nachtmarker flickers twice and cuts. With
// reduced motion every change is a plain cut. The change is a function of the route's
// animation alone, so the system's back gestures (Android's predictive back, the edge swipe
// on iOS) move it with the finger.

/// The themes' words for a screen change (`ThemeDefinition.screenChange`) and their numbers.
abstract final class ScreenChanges {
  static const tearOrLay = 'tearOrLay';
  static const pageTurn = 'pageTurn';
  static const flicker = 'flicker';

  /// The change a shape language usually has (a theme that names none).
  static String usualOf(ThemeShapes shapes) => switch (shapes) {
        ThemeShapes.paperStrips => tearOrLay,
        ThemeShapes.bookPages => pageTurn,
        ThemeShapes.neonMarks => flicker,
      };

  /// How long [change] takes: never longer than [longest]. A word this version doesn't know
  /// is a short fade.
  static Duration durationOf(String change) => switch (change) {
        tearOrLay => const Duration(milliseconds: 380),
        pageTurn => const Duration(milliseconds: 420),
        flicker => const Duration(milliseconds: 180),
        _ => const Duration(milliseconds: 200),
      };

  /// No change takes longer (plan motion-and-sound, Acceptance).
  static const longest = Duration(milliseconds: 450);
}

/// A screen opened the way the theme says (design system section 3). [origin] is where the
/// change starts, in the screen's coordinates: the tab or the page corner that was taken; a
/// picture book's page turns from there (null: the page's lower outer corner). A screen opened
/// with a plain `MaterialPageRoute` changes the same way, from the corner.
ThemedPageRoute<T> themedRoute<T>(
  WidgetBuilder builder, {
  Offset? origin,
  RouteSettings? settings,
  bool fullscreenDialog = false,
}) =>
    ThemedPageRoute<T>(
        builder: builder,
        origin: origin,
        settings: settings,
        fullscreenDialog: fullscreenDialog);

/// The route of [themedRoute].
class ThemedPageRoute<T> extends MaterialPageRoute<T> {
  ThemedPageRoute({
    required super.builder,
    this.origin,
    super.settings,
    super.fullscreenDialog,
  });

  /// Where the change starts, in the screen's coordinates.
  final Offset? origin;
}

/// The Material theme's builder of the look's screen changes: the same on every platform.
class LookPageTransitionsBuilder extends PageTransitionsBuilder {
  const LookPageTransitionsBuilder(this.change);

  /// The theme's word (see [ScreenChanges]).
  final String change;

  @override
  Duration get transitionDuration => ScreenChanges.durationOf(change);

  @override
  Duration get reverseTransitionDuration => ScreenChanges.durationOf(change);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      _ScreenChange(
        route: route,
        change: change,
        animation: animation,
        child: child,
      );

  @override
  bool operator ==(Object other) =>
      other is LookPageTransitionsBuilder && other.change == change;

  @override
  int get hashCode => change.hashCode;
}

class _ScreenChange extends StatefulWidget {
  const _ScreenChange({
    required this.route,
    required this.change,
    required this.animation,
    required this.child,
  });

  final PageRoute<dynamic> route;
  final String change;
  final Animation<double> animation;
  final Widget child;

  @override
  State<_ScreenChange> createState() => _ScreenChangeState();
}

class _ScreenChangeState extends State<_ScreenChange> {
  bool _still = false;
  bool _started = false;

  /// Keeps the screen's state while the change's wrapping comes and goes around it.
  final GlobalKey _screen = GlobalKey(debugLabel: 'screen in its change');

  @override
  void initState() {
    super.initState();
    widget.animation.addStatusListener(_onStatus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = reducedMotionOf(context);
    if (!_started) {
      _started = true;
      // opened while its change already runs (the usual case: the route is built in the
      // frame after its push)
      if (widget.animation.status == AnimationStatus.forward) _sound();
    }
  }

  @override
  void didUpdateWidget(_ScreenChange old) {
    super.didUpdateWidget(old);
    if (!identical(old.animation, widget.animation)) {
      old.animation.removeStatusListener(_onStatus);
      widget.animation.addStatusListener(_onStatus);
    }
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_onStatus);
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    // a change begins: forward when the screen opens, reverse when it is left (also at the
    // end of a back gesture); a back gesture given up runs forward again and is no change
    if (!mounted) return;
    // with reduced motion the cut is made now, not at the change's first tick
    if (_still) setState(() {});
    if (status == AnimationStatus.reverse ||
        (status == AnimationStatus.forward &&
            !widget.route.popGestureInProgress)) {
      _sound();
    }
  }

  /// A back gesture holds the screen (not yet let go to leave it).
  bool get _heldByFinger =>
      widget.route.popGestureInProgress &&
      !_BackGesturesState.leaving(widget.route);

  void _sound() {
    // no rip and no page turn with reduced motion: nothing to hear either
    if (_still) return;
    playLookSound(context, LookEvent.screenChange);
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.route;
    // The finished screen is the screen alone: no layer of the change stays on it. Its own
    // layer lets a change move it without painting it again.
    final body = KeyedSubtree(
      key: _screen,
      child: _BackGestures(
          route: route, child: RepaintBoundary(child: widget.child)),
    );
    return AnimatedBuilder(
      animation: widget.animation,
      child: body,
      builder: (context, child) {
        final v = widget.animation.value;
        if (_still) {
          // a cut in both directions: there while it opens or a finger holds it, gone as
          // soon as it is left (the route still takes the change's time to go)
          final left = widget.animation.status == AnimationStatus.reverse &&
              !_heldByFinger;
          return left ? Offstage(child: child) : child!;
        }
        if (v >= 1) return child!;
        // moved by a finger, and left from where the finger let go: as the finger moved,
        // without easing (the gesture lasts until the change it began has ended)
        final linear = route.popGestureInProgress;
        return switch (widget.change) {
          ScreenChanges.tearOrLay =>
            _laidSheet(linear ? v : Curves.easeOutCubic.transform(v), child!),
          ScreenChanges.pageTurn => _PageTurn(
              progress: linear ? v : Curves.easeInOut.transform(v),
              origin: route is ThemedPageRoute ? route.origin : null,
              child: child!),
          ScreenChanges.flicker => Opacity(opacity: _flicker(v), child: child),
          _ => Opacity(opacity: v, child: child),
        };
      },
    );
  }
}

/// Zeichenblock: the sheet comes down from above the screen and is laid on; leaving, it is
/// torn off upwards. Its lower edge is torn while it moves.
Widget _laidSheet(double t, Widget child) => FractionalTranslation(
      translation: Offset(0, t - 1),
      child: Transform.rotate(
        angle: (1 - t) * -0.03,
        child: DecoratedBox(
          decoration: BoxDecoration(boxShadow: [
            BoxShadow(
                color: Color.fromRGBO(40, 30, 20, 0.28 * (1 - t) + 0.08),
                blurRadius: 18,
                offset: const Offset(0, 6)),
          ]),
          child: ClipPath(clipper: const _TornEdge(), child: child),
        ),
      ),
    );

/// A sheet whose lower edge is torn: a zigzag of small, uneven teeth (the same every time).
class _TornEdge extends CustomClipper<Path> {
  const _TornEdge();

  @override
  Path getClip(Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - 4);
    const step = 14.0;
    var i = 0;
    for (var x = size.width - step; x > -step; x -= step, i++) {
      // uneven teeth between 1 and 8 points, from a fixed sequence
      final depth = 1 + ((i * 37 + 11) % 8).toDouble();
      path.lineTo(math.max(0, x), size.height - depth);
    }
    return path..close();
  }

  @override
  bool shouldReclip(_TornEdge old) => false;
}

/// Nachtmarker: two flickers, then the screen is there.
double _flicker(double v) {
  if (v < 0.25) return 0;
  if (v < 0.45) return 1;
  if (v < 0.7) return 0.3;
  return 1;
}

/// Bilderbuch: the new page is uncovered from [origin] (the tab or the corner that was taken)
/// across the screen, a soft fold running ahead of it.
class _PageTurn extends StatelessWidget {
  const _PageTurn({
    required this.progress,
    required this.origin,
    required this.child,
  });

  final double progress;
  final Offset? origin;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(builder: (context, box) {
      final size = box.biggest;
      // the page's lower outer corner where no tab or corner was given
      final from = origin ?? Offset(rtl ? 0 : size.width, size.height);
      final fold = _Fold.of(size, from, progress);
      return CustomPaint(
        foregroundPainter: _FoldPainter(fold, dark),
        child: ClipPath(clipper: _FoldClipper(fold), child: child),
      );
    });
  }
}

/// The fold of a turning page: everything within [reach] of [from] along [towards] is
/// uncovered.
final class _Fold {
  const _Fold(this.from, this.towards, this.reach, this.span);

  factory _Fold.of(Size size, Offset from, double progress) {
    // towards the corner farthest from where the turn starts
    final corners = [
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ];
    var far = corners.first;
    for (final c in corners) {
      if ((c - from).distanceSquared > (far - from).distanceSquared) far = c;
    }
    final way = far - from;
    final length = way.distance;
    if (length == 0) return _Fold(from, const Offset(0, -1), 0, 0);
    return _Fold(from, way / length, length * progress, size.longestSide * 2);
  }

  final Offset from, towards;
  final double reach, span;

  Offset get _across => Offset(-towards.dy, towards.dx);

  /// The uncovered part: a band from behind [from] up to the fold.
  Path get uncovered {
    final back = from - towards * span, front = from + towards * reach;
    final side = _across * span;
    return Path()
      ..addPolygon(
          [back - side, back + side, front + side, front - side], true);
  }

  @override
  bool operator ==(Object other) =>
      other is _Fold &&
      other.from == from &&
      other.towards == towards &&
      other.reach == reach &&
      other.span == span;

  @override
  int get hashCode => Object.hash(from, towards, reach, span);
}

class _FoldClipper extends CustomClipper<Path> {
  const _FoldClipper(this.fold);

  final _Fold fold;

  @override
  Path getClip(Size size) => fold.uncovered;

  @override
  bool shouldReclip(_FoldClipper old) => old.fold != fold;
}

/// The fold's shade: a soft dark band just behind the fold and a light one on it.
class _FoldPainter extends CustomPainter {
  const _FoldPainter(this.fold, this.dark);

  final _Fold fold;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    if (fold.reach <= 0) return;
    const width = 34.0;
    final at = fold.from + fold.towards * fold.reach;
    final angle = math.atan2(fold.towards.dy, fold.towards.dx);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(at.dx, at.dy)
      ..rotate(angle);
    final band = Rect.fromLTRB(-width, -fold.span, 6, fold.span);
    canvas.drawRect(
        band,
        Paint()
          ..shader = LinearGradient(colors: [
            const Color(0x00000000),
            Color.fromRGBO(30, 20, 10, dark ? 0.34 : 0.16),
            Color.fromRGBO(255, 255, 255, dark ? 0.10 : 0.55),
            const Color(0x00FFFFFF),
          ], stops: const [
            0,
            0.72,
            0.86,
            1
          ]).createShader(band));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FoldPainter old) => old.fold != fold || old.dark != dark;
}

/// The system's ways back, moving the route's change with the finger (the route's public
/// back-gesture handlers): Android's predictive back, and on iOS a swipe from the screen's
/// leading edge. A swipe across the content is none of them: it never changes the screen
/// (plan Decision 3: a page turns only from a tab or the corner).
class _BackGestures extends StatefulWidget {
  const _BackGestures({required this.route, required this.child});

  final PageRoute<dynamic> route;
  final Widget child;

  @override
  State<_BackGestures> createState() => _BackGesturesState();
}

class _BackGesturesState extends State<_BackGestures>
    with WidgetsBindingObserver {
  /// The width of the edge a swipe back starts from on iOS.
  static const _edge = 20.0;

  /// How far the finger went since the edge swipe began; null: no swipe.
  double? _dragged;

  bool get _enabled => widget.route.isCurrent && widget.route.popGestureEnabled;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _swipe.dispose();
    super.dispose();
  }

  // Android's predictive back: the system reports the gesture's progress.

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    if (backEvent.isButtonEvent || !_enabled) return false;
    // from the full screen (the gesture is counted from then on), then where the finger is
    widget.route.handleStartBackGesture(progress: 1);
    widget.route
        .handleUpdateBackGestureProgress(progress: 1 - backEvent.progress);
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) =>
      widget.route
          .handleUpdateBackGestureProgress(progress: 1 - backEvent.progress);

  @override
  void handleCancelBackGesture() => widget.route.handleCancelBackGesture();

  @override
  void handleCommitBackGesture() => _leave();

  static final Expando<bool> _leaving = Expando<bool>();

  /// Whether [route] was let go by a back gesture and is on its way out.
  static bool leaving(Route<dynamic> route) => _leaving[route] ?? false;

  /// Leaves from where the finger let go. (The route's own commit handler starts the change
  /// over from the full screen, which Material's builder hides and the look's changes, a
  /// function of the animation alone, would show as a jump.) The gesture counts as going on
  /// until the change has ended, so the screen keeps moving the way the finger moved it.
  void _leave() {
    final route = widget.route;
    final navigator = route.navigator;
    if (navigator == null) return;
    if (!route.isCurrent) {
      navigator.didStopUserGesture();
      return;
    }
    _leaving[route] = true;
    navigator.pop();
    final animation = route.animation;
    if (animation != null && animation.isAnimating) {
      late final AnimationStatusListener ended;
      ended = (status) {
        animation.removeStatusListener(ended);
        navigator.didStopUserGesture();
      };
      animation.addStatusListener(ended);
    } else {
      navigator.didStopUserGesture();
    }
  }

  // iOS: a swipe from the leading edge.

  void _start(DragStartDetails details) {
    if (!_enabled) return;
    _dragged = 0;
    widget.route.handleStartBackGesture(progress: 1);
  }

  void _update(DragUpdateDetails details, double width, bool rtl) {
    final dragged = _dragged;
    if (dragged == null || width <= 0) return;
    final delta = rtl ? -details.primaryDelta! : details.primaryDelta!;
    final now = _dragged = (dragged + delta).clamp(0.0, width);
    widget.route.handleUpdateBackGestureProgress(progress: 1 - now / width);
  }

  void _end(double velocity, double width) {
    final dragged = _dragged;
    if (dragged == null) return;
    _dragged = null;
    final route = widget.route;
    final leave = velocity.abs() > 350
        ? velocity > 0
        : (width > 0 && dragged / width > 0.5);
    if (leave && route.isCurrent) {
      _leave();
    } else {
      route.handleCancelBackGesture();
    }
  }

  /// Takes a touch on the edge only where a swipe back is possible now, so the first screen
  /// and a screen that may not be left keep their own horizontal drags there.
  void _down(PointerDownEvent event) {
    if (_enabled) _swipe.addPointer(event);
  }

  late final HorizontalDragGestureRecognizer _swipe =
      HorizontalDragGestureRecognizer(debugOwner: this)
        ..onStart = _start
        ..onUpdate = ((d) => _update(d, _width, _rtl))
        ..onEnd = ((d) =>
            _end((_rtl ? -1.0 : 1.0) * (d.primaryVelocity ?? 0), _width))
        ..onCancel = (() => _end(0, _width));
  double _width = 0;
  bool _rtl = false;

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.iOS) return widget.child;
    final rtl = _rtl = Directionality.of(context) == TextDirection.rtl;
    final padding = MediaQuery.paddingOf(context);
    final inset = rtl ? padding.right : padding.left;
    return LayoutBuilder(builder: (context, box) {
      _width = box.maxWidth;
      return Stack(fit: StackFit.passthrough, children: [
        widget.child,
        PositionedDirectional(
          start: 0,
          top: 0,
          bottom: 0,
          width: math.max(_edge, inset),
          child: Listener(
              behavior: HitTestBehavior.translucent, onPointerDown: _down),
        ),
      ]);
    });
  }
}
