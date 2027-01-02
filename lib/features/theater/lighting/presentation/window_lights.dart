// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show LightTarget;

import '../../effects/effects.dart';
import '../domain/window_shaft.dart';
import 'drawn_source.dart';
import 'lights_now.dart';

/// What a `light:window` asks for while it lasts: the window light, the one window it names
/// (null: all of them), and the shafts it draws with where they are aimed (null: at the floor).
typedef _Ask = ({
  WindowLight light,
  LightTarget? only,
  ui.Rect? Function()? onto,
  List<DirectedLight> shafts,
});

/// A drawn window on the stage that no glow step switched off, and where it stands.
typedef _Window = ({DrawnSource source, ui.Rect box});

/// A drawn window of a room that gives light now: the window ([source]) with where it is
/// ([box], stage units), where its patch lies on the floor ([patch]), the patch's [strength]
/// and [colour] (ARGB), and how strongly its light shows as a shaft by itself ([beam], 0: not
/// at all).
typedef _RoomWindow = ({
  DrawnSource source,
  ui.Rect box,
  ui.Offset patch,
  double strength,
  int colour,
  double beam,
});

/// The light of the drawn windows (owner, 2026-12-31), all of it in one place (review of the
/// lighting code, S2): how each glows ([glowOf]), what light it casts ([practicals]) and every
/// shaft of light from one, the ones a `light:window` asks for ([ask]) and the ones a room's
/// windows give by themselves ([ownShafts]). The rule for one window's look is `windowLook`, where
/// a shaft lands `windowShaftLanding`. `StageLights` builds it and calls [update] each frame.
final class WindowLights {
  WindowLights({
    required this.sources,
    required this.now,
    required this.switchedOff,
    required this.changed,
  });

  final DrawnSources sources;
  final LightsNow now;

  /// Whether a glow step switched a window off.
  final bool Function(DrawnSource window) switchedOff;

  /// The windows' glow has to be made again.
  final void Function() changed;

  /// What the shafts are drawn in: the lighting steps' layer, so they lie with the steps' own
  /// beams, over the graded stage and under the particles (`StageLighting` sets it).
  late final Component layer;

  /// The most windows that give light around themselves outdoors (the biggest ones).
  static const int maxLit = 3;

  /// The most windows whose light shows as a shaft (the biggest ones): an asked one's
  /// (`light:window` with `beam: visible`) and the room's own ([ownShafts]) together.
  static const int maxShafts = 2;

  /// How long a room's window shaft takes to follow a change of its patch (a change of time).
  static const double shaftSeconds = 1.2;

  /// The asks that last now, by their light effect's key; the one made last counts.
  final Map<String, _Ask> _asks = {};

  /// The shafts the room's windows give by themselves, by their window.
  final Map<DrawnSource, DirectedLight> _own = {};

  // --- What a story asks for --------------------------------------------------------------------

  /// Whether there is a window to light: the one [only] names, or any.
  bool has(LightTarget? only) => _windowsOf(only).isNotEmpty;

  /// Makes the scene's drawn windows give light as [light] asks, for the light effect [key]
  /// (`light:window`), until [end]: all of them, or only the one [only] names. The effect asked
  /// last counts for a window. With [WindowLight.shaft] a shaft falls from each of the biggest
  /// [maxShafts] windows, in the asked colour or the windows' own ([shaftColour]), [strength]
  /// strong and with a hard edge when [hardEdge] says so, down to the floor beside its window or
  /// onto [onto] (read each frame: a walking role); it follows its window as the picture pans. A
  /// shaft gives no practical of its own (the patches do).
  void ask(String key, WindowLight light,
      {LightTarget? only,
      LightStrength strength = LightStrength.normal,
      bool hardEdge = false,
      ui.Rect? Function()? onto}) {
    end(key);
    _asks[key] = (
      light: light,
      only: only,
      onto: onto,
      shafts: [
        if (light.shaft)
          for (final (i, window) in _windowsOf(only).take(maxShafts).indexed)
            _draw(_Shaft.from(window.box, onto: onto?.call()),
                colour: light.colour ?? shaftColour,
                strength: strength,
                hardEdge: hardEdge,
                seed: i),
      ],
    );
    changed();
  }

  /// Ends the window light of the light effect [key]; its shafts fade out.
  void end(String key) {
    final ask = _asks.remove(key);
    if (ask == null) return;
    for (final shaft in ask.shafts) {
      shaft.stop();
    }
    changed();
  }

  /// A new scene: what was asked for ends.
  void clear() => _asks.keys.toList().forEach(end);

  /// What the light effects ask of [window] now: the ask made last that names it or every
  /// window.
  WindowLight? _askedOf(DrawnSource window) {
    WindowLight? last;
    for (final ask in _asks.values) {
      final only = ask.only;
      if (only == null || identical(sources.of(only), window)) last = ask.light;
    }
    return last;
  }

  // --- The windows ------------------------------------------------------------------------------

  /// Whether [s] is a drawn window that follows the windows' rule: not one in changing colours,
  /// which is a magic light like any other.
  static bool isWindow(DrawnSource s) =>
      s.isA(LightSourceKind.window) && s.light.colour != 'changing';

  /// The drawn windows now, the biggest first, without those a glow step switched off: all of
  /// them, or the one [only] names.
  List<_Window> _windowsOf([LightTarget? only]) {
    final named = only == null ? null : sources.of(only);
    if (only != null && named == null) return const [];
    final offset = sources.offset;
    return _biggestFirst([
      for (final s in sources.all)
        if ((named == null || identical(s, named)) &&
            isWindow(s) &&
            !switchedOff(s))
          (source: s, box: s.box.shift(offset)),
    ], (w) => w.box);
  }

  static List<T> _biggestFirst<T>(List<T> windows, ui.Rect Function(T) box) {
    double area(T w) => box(w).width * box(w).height;
    return windows..sort((a, b) => area(b).compareTo(area(a)));
  }

  /// Where the drawn windows of the scene's picture are now (stage units), the biggest first;
  /// without those a glow step switched off (tests).
  List<ui.Rect> get boxes => [for (final w in _windowsOf()) w.box];

  /// How [window] looks now ([windowLook]): by the time and the room, or as the light effect
  /// that was asked last wants it; nothing by itself while the scene's light sources are off or
  /// its rig is the picture as drawn.
  WindowLook _lookOf(DrawnSource window) {
    final asked = _askedOf(window);
    final grade = now.grade;
    if (asked == null && (now.lightsOff || grade.rig.isAsDrawn)) {
      return darkWindow;
    }
    return windowLook(now.look.timeLook,
        indoors: grade.indoors,
        moon: _moonlit,
        optional: window.light.optional,
        asked: asked);
  }

  /// Whether the key outside is a moon that shines, the time's own or a drawn one (a room's window
  /// shows its light).
  bool get _moonlit {
    final key = now.grade.outsideKey;
    return key.moon && key.shining > 0.05;
  }

  /// The glow of [window] now: its look's ([windowGlow]), in the asked colour, the scan's glow
  /// colour or, cold from outside, the moon's.
  GlowLook? glowOf(DrawnSource window) {
    final look = _lookOf(window);
    final colour = _askedOf(window)?.colour;
    final glow = windowGlow(now.look, look,
        colour: colour,
        coldColour: _moonlit ? now.grade.outsideKey.colour : null);
    if (glow == null || look.cold || colour != null) return glow;
    return now.coloured(glow, window.light.colour);
  }

  /// What of the rig the windows' glow was last made from.
  (bool, bool, bool, int)? _rig;

  /// Notes what of the rig the windows' glow follows (a moon's key that comes or goes on a
  /// change of time's way without a new look) and says so when it is another ([changed]).
  void followRig() {
    final grade = now.grade;
    final rig = (
      grade.indoors,
      grade.rig.isAsDrawn,
      _moonlit,
      _moonlit ? grade.outsideKey.colour : 0
    );
    if (rig == _rig) return;
    _rig = rig;
    changed();
  }

  // --- Each frame -------------------------------------------------------------------------------

  /// The light the windows cast on the stage now ([update]), for the choice of practicals:
  /// - in a room by its setting a patch of light on the floor beside each (plan
  ///   light-sources-and-shapes, "Rooms"; the key itself is off indoors);
  /// - outdoors, where a window glows from inside, a little of its warm light around and below
  ///   it, as strong as the stage is dark, for the biggest [maxLit] windows.
  /// A window a glow step switched off gives none of its own (the key's patch stays).
  List<PracticalCandidate> get practicals => _practicals;
  List<PracticalCandidate> _practicals = const [];

  /// Gives the windows' light as it is now: the practicals, and the shafts at their windows.
  void update(double dt) {
    final room = _roomWindows();
    _practicals = now.grade.indoors ? _patches(room) : _spill();
    _followAsked();
    _drawOwn(dt, room);
  }

  List<PracticalCandidate> _patches(List<_RoomWindow> room) {
    final window = now.catalog.lightSource('window');
    return [
      for (final (i, r) in room.indexed)
        (
          name: 'window#$i',
          practical: Practical(
            x: r.patch.dx / StageGeometry.width,
            y: r.patch.dy / StageGeometry.height,
            rx: window.radius,
            ry: window.radiusY,
            colour: r.colour,
            strength: r.strength,
            inner: window.inner,
          ),
        ),
    ];
  }

  List<PracticalCandidate> _spill() {
    final rig = now.grade.shownRig;
    final need = (1 - rig.ambientLuminance).clamp(0.0, 1.0);
    if (need < 0.08 || rig.isAsDrawn) return const [];
    const w = StageGeometry.width, h = StageGeometry.height;
    final window = now.catalog.lightSource('window');
    final out = <PracticalCandidate>[];
    for (final (:source, :box) in _windowsOf().take(maxLit)) {
      final look = _lookOf(source);
      if (look.spill <= 0) continue;
      final half = math.max(box.width, box.height) / 2 / h;
      final radius = math.max(half * 2.6, 0.09);
      out.add((
        name: 'window#${out.length}',
        practical: Practical(
          x: box.center.dx / w,
          y: (box.center.dy + box.height * 0.35) / h,
          rx: radius,
          ry: radius,
          colour: _askedOf(source)?.colour ?? window.colour,
          strength: (need * look.spill).clamp(0.0, 1.0),
          inner: (half / radius).clamp(0.2, 0.6),
        ),
      ));
    }
    return out;
  }

  /// The drawn windows of a room that give light now (none outside a room), each a
  /// [_RoomWindow]. The patch is the key's by day and under a moon, or the one a `light:window`
  /// asks for; a window a glow step switched off keeps only the key's patch and no shaft; while
  /// the scene's light sources are off or its rig is the picture as drawn, only an asked window
  /// light shows as a shaft.
  List<_RoomWindow> _roomWindows() {
    final grade = now.grade;
    if (!grade.indoors) return const [];
    final key = grade.outsideKey;
    final offset = sources.offset;
    final window = now.catalog.lightSource('window');
    final daylight = key.shining > 0.05 ? math.min(0.7, key.shining) : 0.0;
    final quiet = now.lightsOff || grade.rig.isAsDrawn;
    final out = <_RoomWindow>[];
    for (final s in sources.all) {
      if (!isWindow(s)) continue;
      final off = switchedOff(s);
      final look = off ? darkWindow : _lookOf(s);
      final own = look.patch ?? 0.0;
      final strength = math.max(daylight, own);
      if (strength <= 0.05) continue;
      final box = s.box.shift(offset);
      out.add((
        source: s,
        box: box,
        patch: ui.Offset(box.center.dx, windowPatchY(box.bottom)),
        strength: strength,
        colour: (own > daylight ? _askedOf(s)?.colour : null) ??
            (key.shining > 0.05
                ? key.colour
                : look.cold
                    ? coldWindowColour
                    : window.colour),
        beam: off ? 0.0 : math.max(quiet ? 0.0 : daylight, own),
      ));
    }
    return out;
  }

  // --- The shafts of light ----------------------------------------------------------------------

  /// The colour of a shaft of light from a window now (ARGB): the key's in a room whose time
  /// has one (the moon's light; the daylight leaning toward a pale gold, [daylightShaftOf], so
  /// its shaft shows on white paper: owner, 2026-12-31, "we always want to see the beam"),
  /// else a window's own warm light.
  int get shaftColour {
    final key = now.grade.outsideKey;
    final warm = now.catalog.lightSource('window').colour;
    if (!now.grade.indoors) return warm;
    if (key.shining > 0.05) {
      return key.moon ? key.colour : daylightShaftOf(key.colour);
    }
    return darkSky(now.look.timeLook) ? coldWindowColour : warm;
  }

  /// The shafts a `light:window` draws now (not fading out): they cast shadows like any beam of
  /// a light effect.
  Iterable<DirectedLight> get askedShafts =>
      _asks.values.expand((ask) => ask.shafts);

  /// The shafts a room's windows give by themselves now (not fading out), for tests: unlike the
  /// asked ones they cast no shadow of their own.
  List<DirectedLight> get ownShafts => _own.values.toList();

  /// Draws one shaft of light as wide as its window.
  DirectedLight _draw(_Shaft at,
      {required int colour,
      required int seed,
      LightStrength strength = LightStrength.normal,
      bool hardEdge = false,
      double fadeSeconds = 0.8}) {
    final shaft = DirectedLight(
      origin: at.origin,
      target: at.target,
      colour: colour,
      spreadDeg: 18,
      strength: strength,
      reduceMotion: now.reduceMotion,
      fadeSeconds: fadeSeconds,
      hardEdge: hardEdge,
      originWidth: at.width,
      seed: seed,
      priority: -1,
    );
    layer.add(shaft);
    return shaft;
  }

  /// Keeps the asked shafts at their windows (the picture may pan) and on their target.
  void _followAsked() {
    for (final ask in _asks.values) {
      if (ask.shafts.isEmpty) continue;
      final windows = _windowsOf(ask.only);
      for (final (i, shaft) in ask.shafts.indexed) {
        if (i >= windows.length) break;
        _Shaft.from(windows[i].box, onto: ask.onto?.call()).place(shaft);
      }
    }
  }

  /// The shafts of light a room's windows give by themselves (owner, 2026-12-31: "when inside
  /// and light shines in from the window, we always want to see the beam"): one from each window
  /// that lays a patch on the floor (by day, under a moon, or as a `light:window` asks), from
  /// the biggest [maxShafts], with no story step. A window a `light:window` draws a shaft from
  /// has none of these, and the windows it draws them from count toward [maxShafts], so no
  /// window has two shafts and no room more than two. None outdoors, on a moonless night (its
  /// faint cold glow lays no patch), in a dark room or pitch black, while the scene's light
  /// sources are off, in a rig as drawn, and from a window a glow step switched off.
  ///
  /// Each is softer than an asked one ([windowShaftGain]) and follows its window as the picture
  /// pans, its patch's strength as the time changes (eased over [shaftSeconds]) and its colour;
  /// a new one fades in (at once when a scene begins), one no longer wanted fades out. Still
  /// under reduced motion (no sway), and at every detail level (ADR-0037), as a light effect's
  /// beam is.
  void _drawOwn(double dt, List<_RoomWindow> room) {
    final wanted = {for (final r in _ownWindows(room)) r.source: r};
    _own.removeWhere((window, shaft) {
      if (wanted.containsKey(window) &&
          shaft.reduceMotion == now.reduceMotion) {
        return false;
      }
      shaft.stop();
      return true;
    });
    final step = dt / shaftSeconds;
    for (final MapEntry(key: window, value: r) in wanted.entries) {
      final at = _Shaft.from(r.box);
      final colour = _askedOf(window)?.colour ?? shaftColour;
      final gain = windowShaftGain(math.min(0.7, r.beam));
      if (_own[window] case final shaft?) {
        at.place(shaft);
        shaft
          ..colour = colour
          ..gain += (gain - shaft.gain).clamp(-step, step);
      } else {
        final shaft = _own[window] = _draw(at,
            colour: colour, seed: _own.length, fadeSeconds: shaftSeconds)
          ..gain = gain;
        if (now.snap) shaft.level = 1;
      }
    }
  }

  /// The windows of the [room] that show a shaft of their own.
  Iterable<_RoomWindow> _ownWindows(List<_RoomWindow> room) {
    if (room.isEmpty) return const [];
    bool asked(DrawnSource s) => _askedOf(s)?.shaft ?? false;
    final taken = _windowsOf().where((w) => asked(w.source)).length;
    return _biggestFirst([
      for (final r in room)
        if (r.beam > 0.05 && !asked(r.source)) r,
    ], (r) => r.box).take(math.max(0, maxShafts - taken));
  }
}

/// Where a shaft of light from a window comes from and where it lands (stage units), and how
/// wide it leaves the window: the one rule for the asked shafts and a room's own.
final class _Shaft {
  const _Shaft(this.origin, this.target, this.width);

  /// From the window [box] down to the floor beside it ([windowShaftLanding]), or onto [onto]
  /// (a role a `light:window` aims at).
  factory _Shaft.from(ui.Rect box, {ui.Rect? onto}) {
    final at = windowShaftLanding(x: box.center.dx, width: box.width);
    return _Shaft(
        box.center,
        onto ??
            ui.Rect.fromCenter(
                center: ui.Offset(at.x, at.y),
                width: at.width,
                height: at.height),
        at.from);
  }

  final ui.Offset origin;
  final ui.Rect target;
  final double width;

  void place(DirectedLight shaft) => shaft
    ..origin = origin
    ..target = target
    ..originWidth = width;
}
