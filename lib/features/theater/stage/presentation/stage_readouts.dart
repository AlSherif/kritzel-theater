// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import '../../scene_look/scene_look.dart' show CloudWeather;
import '../../particles/particles.dart' show LitKind, LitParticles;
import '../../weather/weather.dart' show MaterialField;
import 'theater_game.dart';

/// What the stage shows now, read for the probe and the tests (review "Lights & stage" H1:
/// moved out of `TheaterGame`, which keeps only what plays). Built from the game's [looks],
/// [grade], [lighting], [effects] and [views].
extension StageReadouts on TheaterGame {
  /// Whether the stage has look definitions, and whether a rainbow step plays now (the probe).
  ({
    bool defined,
    bool rainbow,
    ({bool drawn, double strength, int bows, int glints}) bow
  }) get lookState => (
        defined: looks.defined,
        rainbow: looks.rainbowShown,
        bow: looks.rainbowState,
      );

  /// The drawn clouds of the views now (the probe; plan drawn-clouds): each cloud's origin
  /// (`layer`, `plate`), its box on the stage, how far it is darkened, the darkest it has been in
  /// its view and how far it has moved.
  List<({String origin, ui.Rect box, double dark, double maxDark, double moved})>
      get cloudState => [
            for (final view in views)
              if (view.drawnClouds case final clouds?)
                for (final c in clouds.clouds)
                  (
                    origin: c.origin,
                    box: c.box,
                    dark: c.dark,
                    maxDark: clouds.maxDark,
                    moved: c.moved,
                  ),
          ];

  /// What the weather does to the drawn clouds now (tests).
  CloudWeather get cloudWeather => looks.cloudWeather;

  /// The weather's light now (the probe; plan weather-renderers).
  ({
    int rain,
    int rainTarget,
    int snow,
    int hail,
    int sparks,
    bool fog,
    double cloudBand,
    double flash,
    ({double channel, bool forks, double struck})? bolt,
  }) get weatherState {
    Iterable<LitParticles> fields(LitKind kind) => [
          ...effects.litOf(kind),
          ...lighting.steps.particles
              .expand((f) => f is MaterialField ? f.fields : [f])
              .whereType<LitParticles>()
              .where((f) => f.recipe.kind == kind && !f.stopping),
        ];
    int alive(LitKind kind) => fields(kind).fold(0, (n, f) => n + f.alive);
    // The latest lightning with a bolt (its strokes are a few hundredths of a second, which a
    // slow frame can step over; the bolt stays until its flash has gone).
    final bolt = looks.flashes.where((f) => f.bolt != null).lastOrNull;
    return (
      rain: alive(LitKind.rain),
      // The most its fields keep alive at the stage's detail level (plan figure-balancing:
      // a test waits for a share of it, whatever the level and the frame rate).
      rainTarget: fields(LitKind.rain).fold(0, (n, f) => n + f.target),
      snow: alive(LitKind.snow),
      hail: alive(LitKind.hail),
      sparks: alive(LitKind.sparks) + alive(LitKind.sparkle),
      fog: looks.fogShown,
      cloudBand: grade.cloudBand,
      flash: grade.totalFlash,
      bolt: bolt == null
          ? null
          : (
              channel: bolt.shown.channel,
              forks: bolt.bolt!.forks.isNotEmpty,
              struck: bolt.struck,
            ),
    );
  }
}
