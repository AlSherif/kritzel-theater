// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show CanvasBackdrop, RoleId;

import '../../effects/effects.dart';
import '../domain/stage_light_source.dart';
import 'drawn_source.dart';
import 'lights_now.dart';
import 'lit_sprite.dart';

/// The night's stars of light (plan light-sources-and-shapes, Decision 4; owner, 2026-12-30): a
/// few faint ones of the night's own when its picture shows none, the ones a scene or a
/// `light:star` asks for, and where they may stand. `StageLights` builds it and calls [update]
/// each frame; the stars are drawn in its [layer].
final class NightStars {
  NightStars({
    required this.sources,
    required this.now,
    required this.figures,
    required this.roleLight,
    required this.layer,
  });

  final DrawnSources sources;
  final LightsNow now;
  final Map<RoleId, LitSprite> Function() figures;
  final LightWords? Function(RoleId role) roleLight;
  final Component layer;

  /// The stars the light effects ask for now, by their key.
  final Map<String, StarSky> _asked = {};

  /// The stars of light shown now (null: none).
  StarLights? get shown => _shown;
  StarLights? _shown;

  /// The skies that are fading out (replaced or ended), until they are gone.
  final List<StarLights> _leaving = [];

  /// Whether the view was taken away (a travel's strip scrolls): no stars of the night's own
  /// then, since the pictures passing by may have drawn ones.
  bool travelling = false;

  /// The detail level's factor on the stars' number and whether they keep their halos
  /// (ADR-0037).
  double factor = 1;
  bool halos = true;

  /// Plays the stars [sky] for the light effect [key] (`light:star`) until [end].
  void ask(String key, StarSky sky) => _asked
    ..remove(key)
    ..[key] = sky;

  /// Ends the stars of the light effect [key].
  void end(String key) => _asked.remove(key);

  /// A new scene: what was asked for ends.
  void clear() => _asked.clear();

  /// Whether the picture shows drawn stars: a plate light, a layer or a canvas item of the
  /// attached view, or a cast figure on stage, of kind star.
  bool get drawn =>
      sources.all.any((s) => s.isA(LightSourceKind.star)) ||
      figures().keys.any((role) => switch (roleLight(role)) {
            final words? => lightWordKind(words.kind) == LightWordKind.source &&
                lightKindOf(words.kind) == LightSourceKind.star,
            null => false,
          });

  /// The light the stars give the scene now (a `light:star` with `starlight yes`): its colour
  /// and how much it lifts the ambient; null for none.
  ({int colour, double strength})? get starlight {
    // A sky that fades out still lights while the next fades in, so the scene's light
    // doesn't jump when one replaces another.
    var strength = 0.0;
    for (final stars in [..._leaving, if (_shown case final now?) now]) {
      strength += stars.sky.starlight * stars.brightness;
    }
    strength = math.min(strength, StarSky.mostStarlight);
    return strength <= 0.005
        ? null
        : (colour: StarSky.starlightColour, strength: strength);
  }

  /// The stars wanted now and their weather's and time's dimming:
  /// - asked for (the light effect's that was asked last, else the scene's `stars` variant's:
  ///   a step is the later, named wish): while stars show at the time ([skyBodyShown]), beside
  ///   drawn stars too;
  /// - else the night's own ([defaultStarSky]): a few faint ones when the picture shows no
  ///   drawn stars, by the weather and the time.
  ({StarSky sky, double dim})? _wanted() {
    final look = now.look;
    final time = look.timeLook;
    final asked = _asked.values.lastOrNull ??
        variantStarSky(now.scene.variants['stars']?.id);
    if (asked != null) {
      return now.shows('star')
          ? (
              sky: asked,
              dim: math.min(1.0, look.stars) * math.min(1.0, time.stars)
            )
          : null;
    }
    // Sunshine a step added hides the night's own stars too.
    if (travelling || !now.shows('star')) return null;
    final own = defaultStarSky(
      time: time,
      weather: look.stars,
      drawnStars: drawn,
      indoors: now.grade.indoors,
      lightsOff: now.lightsOff,
      asDrawn: now.asDrawn,
    );
    return own == null ? null : (sky: own, dim: 1.0);
  }

  /// Shows the stars wanted now ([_wanted]) in the picture's sky, behind the figures and off a
  /// canvas picture's scenery; another sky fades in while the last one fades out.
  void update() {
    final wanted = _wanted();
    final sky =
        wanted?.sky.withCount(math.max(1, (wanted.sky.count * factor).round()));
    final picture = sources.picture;
    if (_shown case final stars? when sky == null || stars.sky != sky) {
      stars.stop();
      _leaving.add(stars);
      _shown = null;
    }
    // A cut takes the old skies along at once; a fading one stays in its picture.
    for (final leaving in _leaving) {
      if (now.snap) {
        leaving.removeFromParent();
      } else {
        leaving
          ..picture = picture
          ..reduceMotion = now.reduceMotion;
      }
    }
    _leaving.removeWhere((s) => now.snap || s.gone);
    if (sky == null) return;
    final stars = _shown ??= () {
      final made = StarLights(
        sky: sky,
        picture: picture,
        avoid: _avoid(),
        cover: () => [
          for (final f in figures().values) f.stageBounds,
          ..._drawnInSky(),
        ],
        starSize: now.look.bodies.clamped().starSize,
        halos: halos,
        reduceMotion: now.reduceMotion,
        snap: now.snap,
      );
      layer.add(made);
      return made;
    }();
    // Another view's picture has its own scenery and sky, and a sky body the time shows or
    // hides changes it: the stars find their places again (only those that have to move).
    final placement = _placement();
    if (!_same(_placedFor, placement)) {
      stars
        ..picture = picture
        ..place(_avoid());
      _placedFor = placement;
    }
    stars
      ..picture = picture
      ..dim = wanted!.dim
      ..twinkle = now.look.glow.twinkle
      ..reduceMotion = now.reduceMotion;
  }

  /// What the stars were placed for ([_placement]).
  List<Object?> _placedFor = const [];

  /// The view's drawn lights that show in the sky now (a sun, a moon, drawn stars, a lamp, a
  /// rainbow; on the plate, as a layer or a canvas item): not one the time hides (a sun layer
  /// at night), nor scenery that only a glow step lights.
  Iterable<DrawnSource> get _inSky =>
      sources.all.where((s) => !s.stepOnly && s.shows);

  /// [boxes], each with its margin ([starClearance]): no star stands on what is drawn in the
  /// sky or leans against it (owner, 2026-12-30).
  static List<ui.Rect> _withClearance(Iterable<ui.Rect> boxes) => [
        for (final box in boxes)
          box.inflate(starClearance(box.width, box.height)),
      ];

  /// What is drawn in the picture's sky where it stands now (a cloud drifts, a sun travels):
  /// the drawn lights that show and the drawn clouds. No star is drawn there.
  List<ui.Rect> _drawnInSky() {
    final offset = sources.offset;
    return _withClearance([
      for (final s in _inSky) s.box.shift(offset),
      ...?sources.view?.cloudBoxes,
    ]);
  }

  /// Where no star is placed: a canvas picture's items and what is drawn in the sky, a sun or
  /// moon on its way (a change of time) at its drawn place, where it stands again afterwards.
  List<ui.Rect> _avoid() {
    final offset = sources.offset;
    return [
      if (sources.view case final view? when view.backdrop is CanvasBackdrop)
        for (final item in view.items)
          DrawnSources.boxOfItem(item).shift(offset).inflate(6),
      ..._withClearance([
        for (final s in _inSky) s.drawnBox.shift(offset),
        ...?sources.view?.cloudBoxes,
      ]),
    ];
  }

  /// What the stars' places depend on: the view (once it stands on the stage, so its boxes
  /// are where they show) and the drawn lights that show, at their drawn places. A cloud's
  /// drift is not among them: the stars it passes are hidden, not moved.
  List<Object?> _placement() => [
        sources.view,
        sources.view?.isMounted ?? false,
        for (final s in _inSky) ...[s, s.drawnBox],
      ];

  static bool _same(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
