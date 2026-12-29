// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../definitions/definitions.dart';
import '../../media/media.dart';
import 'kritzel_look.dart';

/// The visits of this app run (plan motion-and-sound, T1; design system section 6), kept by
/// `KritzelThemeScope` and never stored: which screens were shown already, and for every route
/// with a screen on it that screen's visit now. A screen says it is there through its
/// `ScreenHeading` ([declare]); [observer] tells when it is come back to.
final class VisitLog extends ChangeNotifier {
  /// A test passes a seeded [random] for the grown-ups' graphite "at random".
  VisitLog({math.Random? random}) : _visits = ScreenVisits(random: random);

  final ScreenVisits _visits;
  final Expando<_Shown> _routes = Expando<_Shown>();

  /// For `MaterialApp.navigatorObservers`: a screen that shows again because the screen above
  /// it was left is entered again, at the later pace.
  late final NavigatorObserver observer = _VisitObserver(this);

  /// The log of the nearest `KritzelThemeScope`; what reads it is built again when a visit
  /// changes.
  static VisitLog? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<VisitLogScope>()?.notifier;

  /// The screen [screenId] is on [route]: its first declaration enters it (the first visit of
  /// this run, or a later one). [pictures]: a picture is the screen's point (the grown-ups'
  /// graphite "by content"). A route keeps the screen it was first given.
  ScreenVisit declare(Route<dynamic> route, String screenId,
      {bool pictures = false}) {
    final shown = _routes[route];
    if (shown == null) {
      final entered =
          _routes[route] = _Shown(screenId, _visits.enter(screenId), pictures);
      // what was built on the route before its heading (a body above the heading in the
      // build order) joins the visit in the next frame, not at some later rebuild
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) notifyListeners();
      });
      return entered.visit;
    }
    if (shown.pictures != pictures) {
      shown
        ..pictures = pictures
        ..look = null;
    }
    return shown.visit;
  }

  /// The visit of the screen on [route], or null when none declared itself.
  ScreenVisit? visitOf(Route<dynamic> route) => _routes[route]?.visit;

  /// The screen on [route] shows again (the route above it was left): a new visit.
  void shownAgain(Route<dynamic> route) {
    final shown = _routes[route];
    if (shown == null) return;
    shown
      ..visit = _visits.enter(shown.id)
      ..look = null;
    _tell();
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _tell() {
    // told outside a build: an observer may be called while the navigator builds
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) notifyListeners();
      });
      SchedulerBinding.instance.ensureVisualUpdate();
    } else {
      notifyListeners();
    }
  }

  /// [base] as the screen on [route] shows it: drawing in at the visit's pace and, for a
  /// preset with two graphite variants, in the visit's variant. Without a declared screen,
  /// [base] itself. The same visit gives the same (identical) look.
  KritzelLook lookFor(Route<dynamic>? route, KritzelLook base) {
    final shown = route == null ? null : _routes[route];
    if (shown == null) return base;
    final kept = shown.look;
    if (kept != null && identical(shown.base, base)) return kept;
    shown.base = base;
    return shown.look = base.copyWith(
      visit: shown.visit,
      drawIn: shown.visit.first ? DrawIn.first : DrawIn.later,
      variant: base.shadedMedium == null
          ? null
          : graphiteVariantFor(base.graphite,
              picturesScreen: shown.pictures, visit: shown.visit),
    );
  }
}

class _Shown {
  _Shown(this.id, this.visit, this.pictures);

  final String id;
  ScreenVisit visit;
  bool pictures;
  KritzelLook? base, look;
}

class _VisitObserver extends NavigatorObserver {
  _VisitObserver(this._log);

  final VisitLog _log;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    // A closed sheet, dialog or menu is no coming back: the screen below was there all along.
    if (route is PageRoute && previousRoute != null) {
      _log.shownAgain(previousRoute);
    }
  }
}

/// Carries the [VisitLog] to the components (put there by `KritzelThemeScope`).
class VisitLogScope extends InheritedNotifier<VisitLog> {
  const VisitLogScope(
      {super.key, required VisitLog super.notifier, required super.child});
}

/// What a screen's visit means for what is drawn on it (design system section 6): slowly the
/// first time the screen is shown since the app started, twice as fast afterwards and on
/// coming back. Components get it through the look (`KritzelThemeScope.of`); this is for a
/// caller that wants to know the visit itself.
final class VisitPace {
  const VisitPace._(this.visit);

  /// The visit of the screen [context] is on; without a `ScreenHeading` on its route (or
  /// without the scope's log) nothing counts visits and everything is as the look says.
  static VisitPace of(BuildContext context) {
    final route = ModalRoute.of(context);
    final log = VisitLog.maybeOf(context);
    return VisitPace._(route == null ? null : log?.visitOf(route));
  }

  /// The visit, or null where no screen counts them.
  final ScreenVisit? visit;

  /// Whether this is the screen's first visit of this app run (false where nothing counts).
  bool get first => visit?.first ?? false;

  /// How an element draws in on this visit; null where nothing counts visits.
  DrawIn? get drawIn =>
      visit == null ? null : (first ? DrawIn.first : DrawIn.later);
}

/// The route [context] is on and its screen's look: [base] at the visit's pace.
KritzelLook lookOfVisit(BuildContext context, KritzelLook base) {
  final log = VisitLog.maybeOf(context);
  if (log == null) return base;
  return log.lookFor(ModalRoute.of(context), base);
}

/// The id a `ScreenHeading` gives its screen when it is given none: the route's name, else
/// the heading's [title].
String screenIdOf(Route<dynamic> route, String title) =>
    route.settings.name ?? title;
