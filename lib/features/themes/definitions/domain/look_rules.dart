// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'look_choice.dart';
import 'look_definitions.dart';

// The look's rules that need no painter (design system sections 2 and 6, as the look check
// proved them): how fast things draw in and for how long at most, what counts as a screen's
// first visit, and which variant the grown-ups' graphite shows.

/// What draws in: a written heading (or label), an icon or a logo.
enum DrawnThing { heading, icon, logo }

/// A pace: how fast a thing draws in and the longest it may take, pen lifts and travel included.
final class Pace {
  const Pace(this.pixelsPerSecond, this.maxSeconds);

  final double pixelsPerSecond;
  final double maxSeconds;

  @override
  bool operator ==(Object other) =>
      other is Pace &&
      other.pixelsPerSecond == pixelsPerSecond &&
      other.maxSeconds == maxSeconds;

  @override
  int get hashCode => Object.hash(pixelsPerSecond, maxSeconds);

  @override
  String toString() => 'Pace($pixelsPerSecond px/s, at most $maxSeconds s)';
}

/// The decided numbers (design system section 6; owner, 2026-12-23).
abstract final class LookTimes {
  /// Writing on a screen's first visit, pixels a second.
  static const writingPace = 220.0;

  /// Later visits draw this much faster.
  static const laterFactor = 2.0;

  /// The longest a heading, an icon and a logo take on a first visit and on later ones, seconds.
  static const headingFirst = 5.0, headingLater = 2.5;
  static const iconFirst = 3.0, iconLater = 1.5;
  static const logoFirst = 5.0, logoLater = 2.0;
}

/// The pace for [thing] in [preset]: writing at 220 px/s, icons and logos at the preset's icon
/// pace, twice as fast after the first visit, each with its limit.
Pace paceFor(LookPreset preset, DrawnThing thing, {required bool firstVisit}) =>
    paceOf(thing, iconPace: preset.iconPace, firstVisit: firstVisit);

/// The pace for [thing] where only the preset's [iconPace] is at hand (the painter's style).
Pace paceOf(DrawnThing thing,
    {required double iconPace, required bool firstVisit}) {
  final base = thing == DrawnThing.heading ? LookTimes.writingPace : iconPace;
  final pace = firstVisit ? base : base * LookTimes.laterFactor;
  final limit = switch ((thing, firstVisit)) {
    (DrawnThing.heading, true) => LookTimes.headingFirst,
    (DrawnThing.heading, false) => LookTimes.headingLater,
    (DrawnThing.icon, true) => LookTimes.iconFirst,
    (DrawnThing.icon, false) => LookTimes.iconLater,
    (DrawnThing.logo, true) => LookTimes.logoFirst,
    (DrawnThing.logo, false) => LookTimes.logoLater,
  };
  return Pace(pace, limit);
}

/// How a written text is drawn in so it keeps its limit: the pace (pixels a second) and how
/// much of each pen lift's pause is kept.
final class WritingPlan {
  const WritingPlan(this.pixelsPerSecond, this.liftScale);

  final double pixelsPerSecond;
  final double liftScale;
}

/// The longest pause of one pen lift, travel included, milliseconds.
const maxLiftMilliseconds = 520.0;

/// How long writing [lineLength] pixels of strokes with the pen lifting over [gaps] (the
/// distances between one stroke's end and the next one's start) takes at [plan], seconds: a
/// lift pauses [liftMilliseconds] (scaled) plus its travel at 2.4 times the pace, at most
/// [maxLiftMilliseconds].
double writingSeconds(double lineLength, List<double> gaps, WritingPlan plan,
    {double liftMilliseconds = 70}) {
  var t = lineLength / plan.pixelsPerSecond;
  for (final g in gaps) {
    t += math.min(
            maxLiftMilliseconds,
            liftMilliseconds * plan.liftScale +
                g / (plan.pixelsPerSecond * 2.4) * 1000) /
        1000;
  }
  return t;
}

/// The plan that writes [lineLength] pixels over [gaps] within [pace]'s limit (the look check's
/// rule: a long text writes faster, its pen lifts included; 8 % of the limit is kept in hand).
/// The lifts take at most 40 % of the limit; then the pace rises until the text fits.
WritingPlan fitWriting(double lineLength, List<double> gaps, Pace pace,
    {double liftMilliseconds = 70}) {
  final limit = pace.maxSeconds * 0.92;
  var liftScale = 1.0;
  final lifts = gaps.length * liftMilliseconds / 1000;
  if (lifts > limit * 0.4) liftScale = limit * 0.4 / lifts;
  var plan = WritingPlan(pace.pixelsPerSecond, liftScale);
  while (writingSeconds(lineLength, gaps, plan,
          liftMilliseconds: liftMilliseconds) >
      limit) {
    plan = WritingPlan(plan.pixelsPerSecond * 1.06, liftScale);
  }
  return plan;
}

/// The two variants of the grown-ups' graphite.
enum GraphiteVariant { line, shaded }

/// One visit to a screen: whether it is the first since the app started, and the one random
/// draw for the grown-ups' graphite that everything on the screen shares.
final class ScreenVisit {
  const ScreenVisit(this.screen,
      {required this.first, required this.shadedDraw});

  final String screen;
  final bool first;

  /// The visit's draw for "alternating at random": shaded when true.
  final bool shadedDraw;
}

/// The visits since the app started (design system section 6): a screen's first visit is the
/// first time it is shown in this run, nothing is remembered across starts; each visit, the
/// first or a later one, draws once for the random graphite. A test passes a seeded [random].
final class ScreenVisits {
  ScreenVisits({math.Random? random}) : _random = random ?? math.Random();

  final math.Random _random;
  final Set<String> _seen = {};

  /// A screen is shown (opened, or come back to).
  ScreenVisit enter(String screen) => ScreenVisit(screen,
      first: _seen.add(screen), shadedDraw: _random.nextBool());
}

/// The graphite variant on a screen for the family's [use]: by content, a screen where a
/// picture is the point ([picturesScreen]: home, library covers, the theater frame) is shaded
/// and a working screen line only; at random, the [visit]'s draw.
GraphiteVariant graphiteVariantFor(GraphiteUse use,
        {required bool picturesScreen, required ScreenVisit visit}) =>
    switch (use) {
      GraphiteUse.line => GraphiteVariant.line,
      GraphiteUse.shaded => GraphiteVariant.shaded,
      GraphiteUse.byContent =>
        picturesScreen ? GraphiteVariant.shaded : GraphiteVariant.line,
      GraphiteUse.random =>
        visit.shadedDraw ? GraphiteVariant.shaded : GraphiteVariant.line,
    };
