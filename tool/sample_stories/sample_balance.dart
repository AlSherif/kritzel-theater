// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings.dart'
    show StageFrame;
import 'package:kritzel_theater/features/stories/stage_sets/domain/balance_figures.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_rules.dart'
    show FigureHeightLimits;

// The sample pack's stories rebalanced once (plan figure-balancing, pack 3): the writer placed
// the figures at its sizes on the stage sets of pack 2; each role is balanced once per screen
// (every role of a story is an actor there: it speaks or acts), and every placement and scale
// step of it on that screen changes by the same factor, so the writer's size steps stay; the
// placements then stand inside the picture. The stored sizes keep the stage's limits.

const _whole = (left: 0.0, top: 0.0, right: 1.0, bottom: 1.0);

/// One placement of a role in a scene: a scene's start placement or an enter step.
typedef _Spot = ({RoleId role, FigureRef? figure, StagePoint at, double scale});

/// [script] with each role balanced once per screen (above). [pictureOf] gives a screen's
/// picture on the stage (null: the whole stage), [aspectOf] a figure's aspect (null: gone, its
/// role is left as it is) and [hugeOf] whether its size class is `huge`.
StoryScript balancedScript(StoryScript script,
    {required PictureArea? Function(ScreenRef screen) pictureOf,
    required double? Function(FigureRef figure) aspectOf,
    required bool Function(FigureRef figure) hugeOf}) {
  const base = StageFrame.figureHeightShare;
  final cast = {for (final c in script.cast) c.id: c.figure};
  PictureArea pictureOfScene(Scene scene) => switch (scene.backdrop) {
        ScreenBackdrop(:final screen) => pictureOf(screen) ?? _whole,
        _ => _whole,
      };
  String keyOf(Scene scene) => switch (scene.backdrop) {
        ScreenBackdrop(:final screen) => screen.id,
        _ => '',
      };

  // Each role's first spot per screen, balanced together: its factor.
  final firsts = <String, Map<RoleId, _Spot>>{};
  for (final scene in script.scenes) {
    final seen = firsts.putIfAbsent(keyOf(scene), () => {});
    for (final spot in _spots(scene, cast)) {
      if (_known(spot, aspectOf)) seen.putIfAbsent(spot.role, () => spot);
    }
  }
  final factors = <String, Map<RoleId, double>>{};
  for (final MapEntry(key: screen, value: spots) in firsts.entries) {
    final scene = script.scenes.firstWhere((s) => keyOf(s) == screen);
    final roles = spots.values.toList();
    final balanced = balanceFigures([
      for (final spot in roles)
        (
          id: PlacedFigureId(spot.role.value),
          x: spot.at.x,
          y: spot.at.y,
          height: spot.scale * base,
          aspect: aspectOf(spot.figure!)!,
          kind: BalanceKind.actor,
          huge: hugeOf(spot.figure!),
        ),
    ], pictureOfScene(scene));
    factors[screen] = {
      for (final (i, spot) in roles.indexed)
        spot.role: balanced[i].height / (spot.scale * base),
    };
  }

  double scaled(String screen, RoleId role, double scale) {
    final factor = factors[screen]?[role];
    if (factor == null) return scale;
    return FigureHeightLimits.sizeFactor(scale * factor, baseShare: base)
        .clamp(ScriptLimits.minScale, ScriptLimits.maxScale);
  }

  return script.copyWith(scenes: [
    for (final scene in script.scenes)
      _placed(scene, cast, keyOf(scene), pictureOfScene(scene), scaled,
          aspectOf: aspectOf, hugeOf: hugeOf),
  ]);
}

/// The start placements and enter steps of [scene], in order (the figure null for a role
/// without one).
List<_Spot> _spots(Scene scene, Map<RoleId, FigureRef> cast) => [
      for (final p in scene.onStage)
        (
          role: p.role,
          figure: p.figure ?? cast[p.role],
          at: p.at,
          scale: p.scale
        ),
      for (final step in _enters(scene.timeline))
        (
          role: step.role,
          figure: cast[step.role],
          at: step.to,
          scale: step.scale
        ),
    ];

/// Whether [spot]'s figure is known, with its aspect.
bool _known(_Spot spot, double? Function(FigureRef figure) aspectOf) =>
    spot.figure != null && aspectOf(spot.figure!) != null;

Iterable<EnterStep> _enters(List<TimelineStep> steps) sync* {
  for (final step in steps) {
    if (step is EnterStep) yield step;
    if (step is TogetherStep) yield* _enters(step.steps);
  }
}

/// [scene] with its placements and enter steps at their new sizes ([scaled]) and inside
/// [picture] ([placeFigures]).
Scene _placed(Scene scene, Map<RoleId, FigureRef> cast, String screen,
    PictureArea picture, double Function(String, RoleId, double) scaled,
    {required double? Function(FigureRef figure) aspectOf,
    required bool Function(FigureRef figure) hugeOf}) {
  const base = StageFrame.figureHeightShare;
  final spots = _spots(scene, cast);
  final known = [
    for (final (i, spot) in spots.indexed)
      if (_known(spot, aspectOf)) (index: i, spot: spot)
  ];
  final placed = placeFigures([
    for (final (i, (index: _, :spot)) in known.indexed)
      (
        id: PlacedFigureId('$i'),
        x: spot.at.x,
        y: spot.at.y,
        height: scaled(screen, spot.role, spot.scale) * base,
        aspect: aspectOf(spot.figure!)!,
        kind: BalanceKind.actor,
        huge: hugeOf(spot.figure!),
      ),
  ], picture);
  // Spots in order: the start placements first, then the enter steps.
  final at = <int, StagePoint>{
    for (final (i, (:index, spot: _)) in known.indexed)
      index:
          StagePoint(placed[i].x.clamp(0.0, 1.0), placed[i].y.clamp(0.0, 1.0)),
  };
  var next = scene.onStage.length;
  TimelineStep step(TimelineStep s) {
    if (s is TogetherStep) {
      return TogetherStep([for (final t in s.steps) step(t)], extras: s.extras);
    }
    if (s is ScaleStep) {
      // A scale step is a size in the same units as a placement's: it changes by its role's
      // factor too, so the writer's growing and shrinking stays.
      return ScaleStep(s.role, scaled(screen, s.role, s.factor),
          duration: s.duration, extras: s.extras);
    }
    if (s is! EnterStep) return s;
    final index = next++;
    return EnterStep(s.role, at[index] ?? s.to,
        from: s.from,
        scale: scaled(screen, s.role, s.scale),
        duration: s.duration,
        peek: s.peek,
        extras: s.extras);
  }

  var placement = 0;
  return scene.copyWith(
    onStage: [
      for (final p in scene.onStage)
        () {
          final index = placement++;
          return Placement(
            role: p.role,
            at: at[index] ?? p.at,
            facing: p.facing,
            scale: scaled(screen, p.role, p.scale),
            figure: p.figure,
            extras: p.extras,
          );
        }(),
    ],
    timeline: [for (final s in scene.timeline) step(s)],
  );
}
