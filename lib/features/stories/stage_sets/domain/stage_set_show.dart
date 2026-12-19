// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/story_script/story_script.dart';

import 'stage_preview.dart';
import 'stage_set.dart';

/// Who plays in a show of a stage set (ADR-0015): its live placed figures as roles, split
/// into the [cast] and the [overflow] that is painted still.
///
/// A role is one library figure over all screens: the k-th live placement of a figure on a
/// screen plays the figure's k-th role, so the same figure placed on two screens is one cast
/// member that glides across a pan (and two of it on one screen are two members). A fixed
/// silent placement is never a role: it is painted into its screen's flat image, even where the
/// same figure is live elsewhere.
final class StageSetCasting {
  StageSetCasting._(this.cast, this.overflow, this._roles);

  /// The cast members, each as its first placement: actors first, then fixed figures that make
  /// sounds, then movable ones, each group by first appearance (screen, then screen order).
  final List<PlacedFigure> cast;

  /// The roles past the cast limit, as their first placements, in the same order.
  final List<PlacedFigure> overflow;

  /// Index in `[...cast, ...overflow]` of each live placement, by screen and placement id.
  final Map<(ScreenId, PlacedFigureId), int> _roles;

  /// All roles (cast and overflow): the distinct live figures over all screens.
  int get roles => cast.length + overflow.length;

  /// The cast index of [figure] placed on [screen]; null if it is not cast (fixed and silent,
  /// gone from the library or over the limit).
  int? castIndex(StageScreen screen, PlacedFigure figure) {
    final index = _roles[(screen.id, figure.id)];
    return index != null && index < cast.length ? index : null;
  }

  /// The live placements on [screen] whose role is over the limit, in screen order: painted
  /// still into the screen's preview flat.
  List<PlacedFigure> stillOn(StageScreen screen) => [
        for (final f in screen.figures)
          if (_roles[(screen.id, f.id)] case final i? when i >= cast.length) f,
      ];
}

/// The roles of [set] (see [StageSetCasting]) from its live placements whose library figure is
/// [available], split at the cast limit: at most [ScriptLimits.maxCharacters] - [extras] are cast
/// (six since ADR-0022), the rest overflow.
StageSetCasting stageSetCasting(StageSet set,
    {int extras = 0, bool Function(FigureRef figure)? available}) {
  // Roles by key (figure, occurrence on a screen), in order of first appearance.
  final firstOf = <(FigureRef, int), PlacedFigure>{};
  final keyOf = <(ScreenId, PlacedFigureId), (FigureRef, int)>{};
  for (final screen in set.screens) {
    final seen = <FigureRef, int>{};
    for (final f in screen.figures) {
      if (!f.isLive || !(available?.call(f.figure) ?? true)) continue;
      final occurrence = seen[f.figure] ?? 0;
      seen[f.figure] = occurrence + 1;
      final key = (f.figure, occurrence);
      firstOf.putIfAbsent(key, () => f);
      keyOf[(screen.id, f.id)] = key;
    }
  }
  final keys = firstOf.keys.toList();
  final ordered = [
    for (final role in [StageRole.actor, StageRole.fixed, StageRole.movable])
      for (final key in keys)
        if (firstOf[key]!.role == role) key,
  ];
  final index = {for (final (i, key) in ordered.indexed) key: i};
  final room = (ScriptLimits.maxCharacters - extras)
      .clamp(0, ScriptLimits.maxCharacters);
  final firsts = [for (final key in ordered) firstOf[key]!];
  return StageSetCasting._(
    firsts.take(room).toList(),
    firsts.skip(room).toList(),
    {for (final MapEntry(:key, :value) in keyOf.entries) key: index[value]!},
  );
}

/// [figure] of a stage set as a figure of the show: in place from the start at its size,
/// looking where it looks; it says hello with its stage set name if it makes
/// sounds, else it wiggles; a fixed one never moves.
ShowFigure stageSetShowFigure(PlacedFigure figure) => ShowFigure(
      figure: figure.figure,
      name: figure.name,
      speaks: figure.makesSounds,
      moves: figure.role != StageRole.fixed,
      at: StagePoint(figure.x, figure.y),
      scale: figure.scale,
      facing: figure.facing,
    );

/// The script's direction of a way's direction (all four, ADR-0022).
StageDirection stageDirection(ScreenDirection direction) => switch (direction) {
      ScreenDirection.left => StageDirection.left,
      ScreenDirection.right => StageDirection.right,
      ScreenDirection.up => StageDirection.up,
      ScreenDirection.down => StageDirection.down,
    };

/// The play-through of [set] ("try on stage", "Play through"): one scene per screen in path
/// order. Scene 1 opens with the curtain, each later scene pans along its way
/// ([ScreenWay.toward], any of the four directions); a way with a repeating tile opens its
/// scene with a travel over it for [ScreenWay.loopScreens] screens: the roles that stood on the
/// previous screen too travel along (they stay and walk while the tiles go by), the ones new on
/// this screen arrive with it. Each scene stands on its screen's flat image ([flats] by
/// screen id; paper if it has none), a way's tile on [tiles] (by the id of the screen the way
/// leads into; a paper tile is its fill, a plate tile without an image is paper).
///
/// The [casting]'s cast stands in place on the screens it is placed on, at its placed size (a
/// figure on two screens glides across the pan); the [extras] from the library enter on the first screen as
/// in [buildPreviewScript] and go along to the end. The narrator opens; each role's first
/// appearance says hello (makes sounds) or wiggles, with the name and "makes sounds" of that
/// first placement; nobody bounces in between (owner, 2026-12-14: only a script step or a
/// setting makes a figure jump); each later scene starts with the narrator's [onwards]; the last
/// ends with the ending line and the exits of the actors, movable figures (by the last screen's
/// placement) and extras. If the estimate exceeds [ScriptLimits.maxLength], greetings
/// after the first screen become wiggles, then the travels are shortened to fit, then every
/// greeting becomes a wiggle.
///
/// Throws an [ArgumentError] for more than [ScriptLimits.maxCharacters] figures in all, or a
/// stage set beyond the script's limits (more than [ScriptLimits.maxScenes] screens or a loop of
/// several tiles; [StageSetLimits] rules them out).
StoryScript buildStageSetShow(
  StageSet set, {
  required StageSetCasting casting,
  required Map<ScreenId, DrawingRef> flats,
  Map<ScreenId, DrawingRef> tiles = const {},
  List<ShowFigure> extras = const [],
  required ShowTexts texts,
  required String onwards,
}) {
  final count = casting.cast.length + extras.length;
  if (count > ScriptLimits.maxCharacters) {
    throw ArgumentError(
        'At most ${ScriptLimits.maxCharacters} figures, got $count');
  }
  if (set.screens.length > ScriptLimits.maxScenes) {
    throw ArgumentError('At most ${ScriptLimits.maxScenes} screens, '
        'got ${set.screens.length}');
  }
  if (set.screens.any((s) => (s.way?.loop.length ?? 0) > 1)) {
    throw ArgumentError('A way has one repeating tile');
  }
  final builder =
      _ShowBuilder(set, casting, flats, tiles, extras, texts, onwards: onwards);
  var script = builder.build();
  if (estimateLength(script) <= ScriptLimits.maxLength) return script;
  builder.greetLater = false;
  script = builder.build();
  final length = estimateLength(script);
  if (length <= ScriptLimits.maxLength) return script;
  final travelTime = script.scenes.fold(Duration.zero,
      (sum, scene) => sum + (scene.travel?.duration ?? Duration.zero));
  if (travelTime > Duration.zero) {
    final room = ScriptLimits.maxLength - (length - travelTime);
    builder.travelShare =
        (room.inMicroseconds / travelTime.inMicroseconds).clamp(0.0, 1.0);
    script = builder.build();
    if (estimateLength(script) <= ScriptLimits.maxLength) return script;
  }
  builder.greetFirst = false;
  return builder.build();
}

/// Builds the play-through with the current fallbacks.
final class _ShowBuilder {
  _ShowBuilder(
      this.set, this.casting, this.flats, this.tiles, this.extras, this.texts,
      {required this.onwards});

  final StageSet set;
  final StageSetCasting casting;
  final Map<ScreenId, DrawingRef> flats;
  final Map<ScreenId, DrawingRef> tiles;
  final List<ShowFigure> extras;
  final ShowTexts texts;
  final String onwards;

  /// Roles first appearing after the first screen say hello (else they wiggle).
  bool greetLater = true;

  /// Roles first appearing on the first screen, and the extras, say hello.
  bool greetFirst = true;

  /// Share of its default duration each travel scrolls (shortened to fit the length).
  double travelShare = 1;

  /// The shortest travel scroll.
  static const _minTravel = Duration(seconds: 1);

  static RoleId _role(int i) => RoleId('figure-${i + 1}');

  StoryScript build() {
    final members = [
      for (final f in casting.cast) stageSetShowFigure(f),
      ...extras,
    ];
    final castCount = casting.cast.length;
    // Where the extras stand once they have entered (they go along to the next screens).
    final extraAt = [
      for (var j = 0; j < extras.length; j++)
        StagePoint(0.15 + 0.7 * (j + 0.5) / extras.length, previewGround),
    ];
    StageSide extraFrom(int j) => j.isEven ? StageSide.left : StageSide.right;
    final greeted = <int>{};
    final last = set.screens.length - 1;

    TimelineStep together(List<TimelineStep> steps) =>
        steps.length == 1 ? steps.single : TogetherStep(steps);

    // A role's first appearance: hello if it makes sounds (and [hello] allows), else a wiggle.
    List<TimelineStep> greet(int i, bool hello) {
      if (!greeted.add(i) || !members[i].acts) return const [];
      final figure = members[i];
      if (!(figure.speaks && hello)) return [WiggleStep(_role(i))];
      return [
        SayStep(
            RoleSpeaker(_role(i)),
            switch (figure.name) {
              final name? => texts.hello(name),
              null => texts.helloUnnamed,
            }),
      ];
    }

    final scenes = <Scene>[];
    var before = <RoleId>{};
    for (final (k, screen) in set.screens.indexed) {
      // The cast placed on this screen, in cast order.
      final placed = [
        for (final f in screen.figures)
          if (casting.castIndex(screen, f) case final i?) (i, f),
      ]..sort((a, b) => a.$1.compareTo(b.$1));
      final hello = k == 0 ? greetFirst : greetLater && greetFirst;
      final moving = [
        // By this screen's placement: a figure fixed here stays put even if it moves elsewhere.
        for (final (i, f) in placed)
          if (f.role != StageRole.fixed) i,
        for (var j = 0; j < extras.length; j++) castCount + j,
      ];
      final timeline = <TimelineStep>[
        SayStep(const Narrator(), k == 0 ? texts.opening : onwards),
        for (final (i, _) in placed) ...greet(i, hello),
        if (k == 0)
          for (var j = 0; j < extras.length; j++) ...[
            EnterStep(_role(castCount + j), extraAt[j], from: extraFrom(j)),
            ...greet(castCount + j, greetFirst),
          ],
        if (k == last) ...[
          SayStep(const Narrator(), texts.ending),
          if (moving.isNotEmpty)
            together([
              for (final i in moving)
                ExitStep(_role(i),
                    toward: i.isEven ? StageSide.left : StageSide.right),
            ]),
        ],
      ];
      final way = screen.way;
      final onStage = [
        for (final (i, f) in placed)
          Placement(
              role: _role(i),
              at: StagePoint(f.x, f.y),
              facing: f.facing,
              scale: placementScale(f.scale)),
        if (k > 0)
          for (var j = 0; j < extras.length; j++)
            Placement(
                role: _role(castCount + j),
                at: extraAt[j],
                // An extra keeps looking the way it entered.
                facing: extraFrom(j) == StageSide.left
                    ? Facing.right
                    : Facing.left),
      ];
      final here = [for (final p in onStage) p.role];
      scenes.add(Scene(
        id: 'screen-${k + 1}',
        transition: way == null
            ? const Curtain()
            : Pan(toward: stageDirection(way.toward)),
        backdrop: switch (flats[screen.id]) {
          final flat? => ImageBackdrop(flat),
          null => Backdrop.paper,
        },
        onStage: onStage,
        travel: switch (way) {
          ScreenWay(loop: [final tile], :final loopScreens, :final toward) =>
            Travel(
              tile: switch (tile) {
                PaperScreenBase(:final fill) => CanvasBackdrop(fill: fill),
                PlateScreenBase() => switch (tiles[screen.id]) {
                    final flat? => ImageBackdrop(flat),
                    null => Backdrop.paper,
                  },
              },
              screens: loopScreens,
              toward: stageDirection(toward),
              duration: _travelTime(loopScreens),
              travellers: [
                for (final role in here)
                  if (before.contains(role)) role
              ],
            ),
          _ => null,
        },
        timeline: timeline,
      ));
      // On stage at the end of this screen: its placements and, after the first, the extras
      // that entered there.
      before = {
        ...here,
        if (k == 0)
          for (var j = 0; j < extras.length; j++) _role(castCount + j),
      };
    }
    return StoryScript(cast: [
      for (var i = 0; i < members.length; i++)
        CastMember(
          id: _role(i),
          name: members[i].name ?? texts.unnamed,
          figure: members[i].figure,
        ),
    ], scenes: scenes);
  }

  Duration _travelTime(int screens) {
    final full = TimingDefaults.travelPerScreen * screens;
    final capped = full > ScriptLimits.maxTravelDuration
        ? ScriptLimits.maxTravelDuration
        : full;
    final shortened =
        Duration(milliseconds: (capped.inMilliseconds * travelShare).floor());
    return shortened < _minTravel ? _minTravel : shortened;
  }
}
