// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories_model.dart'
    show
        Backdrop,
        CanvasBackdrop,
        CastMember,
        Change,
        Cut,
        DrawingRef,
        EnterStep,
        ExitStep,
        Facing,
        ImageBackdrop,
        Narrator,
        Pan,
        PaperScreenBase,
        PlacedFigure,
        Placement,
        PlateScreenBase,
        RoleId,
        RoleSpeaker,
        SayStep,
        Scene,
        SceneLook,
        ScreenDirection,
        ScreenId,
        ScreenWay,
        ScriptLimits,
        ShowFigure,
        StageDirection,
        StagePoint,
        StageRole,
        StageSet,
        StageSetCasting,
        StoryScript,
        TimelineStep,
        TimingDefaults,
        TogetherStep,
        Travel,
        WiggleStep,
        lengthForLimits;

import 'stage_preview.dart';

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
/// order. Scene 1 opens with the show's opening, each later scene pans along its way
/// ([ScreenWay.toward], any of the four directions); a way with a repeating tile opens its
/// scene with a travel over it for [ScreenWay.loopScreens] screens: the roles that stood on the
/// previous screen too travel along (they stay and walk while the tiles go by), the ones new on
/// this screen arrive with it. Each scene stands on its screen's flat image ([flats] by
/// screen id; paper if it has none), a way's tile on [tiles] (by the id of the screen the way
/// leads into; a paper tile is its fill, a plate tile without an image is paper). A stage set
/// has no time of day: every scene plays at the one the [lightKinds] of its screens and figures
/// suggest ([showLook]).
///
/// The [casting]'s cast stands in place on the screens it is placed on, at its placed size (a
/// figure on two screens glides across the pan); the [extras] from the library enter on the first screen as
/// in [buildPreviewScript] and go along to the end. The narrator opens; each role's first
/// appearance says hello (makes sounds) or wiggles, with the name and "makes sounds" of that
/// first placement; nobody bounces in between (owner, 2026-12-14: only a script step or a
/// setting makes a figure jump); each later scene starts with the narrator's [onwards]; the last
/// ends with the ending line and the exits of the actors, movable figures (by the last screen's
/// placement) and extras. If the estimate exceeds [ScriptLimits.maxPlayThroughLength], greetings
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
  Iterable<String> lightKinds = const [],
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
  final builder = _ShowBuilder(set, casting, flats, tiles, extras, texts,
      onwards: onwards, look: showLook(lightKinds));
  const limit = ScriptLimits.maxPlayThroughLength;
  var script = builder.build();
  if (lengthForLimits(script) <= limit) return script;
  builder.greetLater = false;
  script = builder.build();
  final length = lengthForLimits(script);
  if (length <= limit) return script;
  final travelTime = script.scenes.fold(Duration.zero,
      (sum, scene) => sum + (scene.travel?.duration ?? Duration.zero));
  if (travelTime > Duration.zero) {
    final room = limit - (length - travelTime);
    builder.travelShare =
        (room.inMicroseconds / travelTime.inMicroseconds).clamp(0.0, 1.0);
    script = builder.build();
    if (lengthForLimits(script) <= limit) return script;
  }
  builder.greetFirst = false;
  return builder.build();
}

/// Builds the play-through with the current fallbacks.
final class _ShowBuilder {
  _ShowBuilder(
      this.set, this.casting, this.flats, this.tiles, this.extras, this.texts,
      {required this.onwards, required this.look});

  final StageSet set;
  final StageSetCasting casting;
  final Map<ScreenId, DrawingRef> flats;
  final Map<ScreenId, DrawingRef> tiles;
  final List<ShowFigure> extras;
  final ShowTexts texts;
  final String onwards;
  final SceneLook look;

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
    StageDirection extraFrom(int j) =>
        j.isEven ? StageDirection.left : StageDirection.right;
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
                    toward:
                        i.isEven ? StageDirection.left : StageDirection.right),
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
                facing: extraFrom(j) == StageDirection.left
                    ? Facing.right
                    : Facing.left),
      ];
      final here = [for (final p in onStage) p.role];
      scenes.add(Scene(
        id: 'screen-${k + 1}',
        transition: switch (way) {
          // The show's opening reveals the first scene.
          null when k == 0 => const Cut(),
          null => Change.between,
          final way => Pan(toward: stageDirection(way.toward)),
        },
        look: look,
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
