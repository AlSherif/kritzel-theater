// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math';

import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

/// Id of a stage set (ADR-0015). A stage set imported from an M2.5 saved backdrop keeps the
/// backdrop's id.
extension type const StageSetId(String value) {}

/// Id of a screen of a stage set: random, kept across edits.
extension type const ScreenId(String value) {}

/// Id of a figure placed in a screen: random, kept across edits, new in a copy. An imported
/// backdrop item keeps its item id.
extension type const PlacedFigureId(String value) {}

/// A new 128-bit random id as 32 lowercase hex characters, from [random] (default
/// `Random.secure()`); safe as a file name.
String newStageSetId([Random? random]) {
  final source = random ?? Random.secure();
  final buffer = StringBuffer();
  for (var i = 0; i < 16; i++) {
    buffer.write(source.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

/// What a placed figure does in a stage set (ADR-0015): a *fixed* one never moves, a *movable*
/// one may be moved by a story, an *actor* takes part.
enum StageRole { fixed, movable, actor }

/// The direction of the way from one screen to the next (the screens form a path).
enum ScreenDirection { left, right, up, down }

/// Limits of a stage set (ADR-0015; owner, 2026-12-10).
abstract final class StageSetLimits {
  static const minScreens = 1;
  static const maxScreens = 6;

  /// Placed figures per screen.
  static const maxFigures = 24;

  /// Scale range of a figure painted into the flat image (fixed and silent).
  static const minFlatScale = 0.1;
  static const maxFlatScale = 3.0;

  /// Scale range of a live figure: it stands on stage at its placement's scale, so the script's
  /// range applies (ADR-0022).
  static const minLiveScale = ScriptLimits.minScale;
  static const maxLiveScale = ScriptLimits.maxScale;

  /// Title and figure name as stored, in Unicode code points: a safe margin above the longest
  /// text the AI scan writes (a figure's name holds 1,000 characters, `FigureLimits.maxNameLength`
  /// of drawings), so a name placed from the library or a title the AI suggests is never cut
  /// (owner, 2026-12-15: nothing the AI returns is cut).
  static const maxNameLength = 1000;

  /// Title and figure name as the family types them, in code points (a field showing a longer
  /// value allows its length).
  static const maxTypedNameLength = 40;

  /// Setting description as stored, in code points (a safe margin, like [maxNameLength]).
  static const maxSettingLength = 1000;

  /// Setting description as the family types it, in code points.
  static const maxTypedSettingLength = 500;

  /// Figure description, in code points.
  static const maxDescriptionLength = 200;

  /// Screens scrolled through a loop.
  static const maxLoopScreens = 8;

  /// Directions a way may take: all four, as `Pan` and `Travel` go (ADR-0022).
  static const wayDirections = {
    ScreenDirection.left,
    ScreenDirection.right,
    ScreenDirection.up,
    ScreenDirection.down,
  };

  /// Tiles of a loop: one, as a script's `Travel` has one tile (several tiles in a scene are not
  /// planned now, owner 2026-12-18; the stage set format holds up to [maxFormatLoopTiles]).
  static const maxLoopTiles = 1;

  /// Tiles of a loop the format can hold.
  static const maxFormatLoopTiles = 3;
}

/// The limit of a text field that starts with [initial]: [typed] (what the family may type), or
/// the length of a longer value it shows (an AI title or a library figure's name), so showing and
/// editing it never cuts it (owner, 2026-12-15).
int typedStageTextLimit(int typed, String? initial) =>
    max(typed, initial?.runes.length ?? 0);

/// [text] trimmed, empty → null, cut to [maxLength] code points.
String? normalizeStageText(String? text, int maxLength) {
  final trimmed = text?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  final runes = trimmed.runes;
  if (runes.length <= maxLength) return trimmed;
  return String.fromCharCodes(runes.take(maxLength)).trim();
}

/// A stage set (UI "Kulisse" / "Stage set", ADR-0015): a title, a setting description and
/// screens, each with a base and placed figures carrying their roles. The start of a story.
final class StageSet {
  /// Normalizes [title], [setting] ([normalizeStageText]) and [tags] ([normalizeTags]).
  /// Throws an [ArgumentError] for a screen count outside
  /// [StageSetLimits.minScreens]..[StageSetLimits.maxScreens], two screens with one id, a way on
  /// the first screen or a later screen without one.
  StageSet({
    required this.id,
    String? title,
    String? setting,
    required List<StageScreen> screens,
    Iterable<String> tags = const [],
    required this.createdAt,
    required this.updatedAt,
  })  : title = normalizeStageText(title, StageSetLimits.maxNameLength),
        setting = normalizeStageText(setting, StageSetLimits.maxSettingLength),
        screens = List.unmodifiable(screens),
        tags = normalizeTags(tags) {
    if (screens.length < StageSetLimits.minScreens ||
        screens.length > StageSetLimits.maxScreens) {
      throw ArgumentError('A stage set has ${StageSetLimits.minScreens}..'
          '${StageSetLimits.maxScreens} screens, got ${screens.length}');
    }
    if ({for (final s in screens) s.id}.length != screens.length) {
      throw ArgumentError('Two screens of a stage set share an id');
    }
    if (screens.first.way != null) {
      throw ArgumentError('The first screen has no way in');
    }
    if (screens.skip(1).any((s) => s.way == null)) {
      throw ArgumentError('Every screen after the first has a way in');
    }
  }

  final StageSetId id;
  final String? title;
  final String? setting;
  final List<StageScreen> screens;

  /// The family's tags, sorted case-insensitively.
  final List<String> tags;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// This stage set with the given fields changed. A [title] or [setting] of `''` clears it;
  /// null keeps it.
  StageSet withChanges({
    String? title,
    String? setting,
    List<StageScreen>? screens,
    Iterable<String>? tags,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) =>
      StageSet(
        id: id,
        title: title ?? this.title,
        setting: setting ?? this.setting,
        screens: screens ?? this.screens,
        tags: tags ?? this.tags,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  /// The library figures this stage set shows: its screens' plates (loop tiles included) and
  /// placed figures, by id (a plate still in use must not be deleted with a draft, ADR-0015).
  Set<String> get usedFigures => {for (final s in screens) ...s.usedFigures};

  /// A copy under [newId]: new screen and figure ids, the same title, setting, tags and look.
  StageSet copied(StageSetId newId, {Random? random, required DateTime now}) =>
      StageSet(
        id: newId,
        title: title,
        setting: setting,
        screens: [for (final s in screens) s.copied(random: random)],
        tags: tags,
        createdAt: now,
        updatedAt: now,
      );
}

/// One screen of a stage set: a [base], the figures placed on it (painted in list order, back
/// to front) and, from the second screen on, the [way] in from the previous one.
final class StageScreen {
  /// Throws an [ArgumentError] for more than [StageSetLimits.maxFigures] figures or two figures
  /// with one id.
  StageScreen({
    ScreenId? id,
    required this.base,
    List<PlacedFigure> figures = const [],
    this.way,
    Random? random,
  })  : id = id ?? ScreenId(newStageSetId(random)),
        figures = List.unmodifiable(figures) {
    if (figures.length > StageSetLimits.maxFigures) {
      throw ArgumentError('A screen has at most ${StageSetLimits.maxFigures} '
          'figures, got ${figures.length}');
    }
    if ({for (final f in figures) f.id}.length != figures.length) {
      throw ArgumentError('Two figures of a screen share an id');
    }
  }

  final ScreenId id;
  final ScreenBase base;
  final List<PlacedFigure> figures;
  final ScreenWay? way;

  /// The library figures this screen shows: its base's and loop tiles' plates and its placed
  /// figures, by id.
  Set<String> get usedFigures => {
        for (final base in [base, ...?way?.loop])
          if (base case PlateScreenBase(:final plate)) plate.id,
        for (final f in figures) f.figure.id,
      };

  /// This screen with the given fields changed, keeping its [id].
  StageScreen withChanges({ScreenBase? base, List<PlacedFigure>? figures}) =>
      StageScreen(
          id: id,
          base: base ?? this.base,
          figures: figures ?? this.figures,
          way: way);

  /// This screen with the way in [way] (null: the first screen), keeping its [id].
  StageScreen withWay(ScreenWay? way) =>
      StageScreen(id: id, base: base, figures: figures, way: way);

  /// The same screen under new screen and figure ids.
  StageScreen copied({Random? random}) => StageScreen(
        base: base,
        figures: [for (final f in figures) f.copied(random: random)],
        way: way,
        random: random,
      );
}

/// What a screen is painted on.
sealed class ScreenBase {
  const ScreenBase();
}

/// A paper canvas with a [fill].
final class PaperScreenBase extends ScreenBase {
  const PaperScreenBase([this.fill = Fill.paper]);

  final Fill fill;
}

/// A background plate (a figure of the library, ADR-0015), shown contained and centred on paper.
final class PlateScreenBase extends ScreenBase {
  const PlateScreenBase(this.plate);

  final FigureRef plate;
}

/// The way in to a screen from the previous one: the direction [toward] and an optional loop of
/// tile bases scrolled for [loopScreens] screens before this one (used by wide stage sets).
final class ScreenWay {
  /// Throws an [ArgumentError] for a direction outside [StageSetLimits.wayDirections], more
  /// than [StageSetLimits.maxLoopTiles] tiles, or [loopScreens] not 0 without a loop and
  /// 1..[StageSetLimits.maxLoopScreens] with one.
  ScreenWay({
    required this.toward,
    List<ScreenBase> loop = const [],
    this.loopScreens = 0,
  }) : loop = List.unmodifiable(loop) {
    if (!StageSetLimits.wayDirections.contains(toward)) {
      throw ArgumentError('A way goes ${StageSetLimits.wayDirections}, '
          'got $toward');
    }
    if (loop.length > StageSetLimits.maxLoopTiles) {
      throw ArgumentError('A loop has at most ${StageSetLimits.maxLoopTiles} '
          'tiles, got ${loop.length}');
    }
    final validScreens = loop.isEmpty
        ? loopScreens == 0
        : loopScreens >= 1 && loopScreens <= StageSetLimits.maxLoopScreens;
    if (!validScreens) {
      throw ArgumentError('Loop screens: 0 without a loop, '
          '1..${StageSetLimits.maxLoopScreens} with one, got $loopScreens');
    }
  }

  final ScreenDirection toward;
  final List<ScreenBase> loop;
  final int loopScreens;

  /// This way going [toward] instead.
  ScreenWay withDirection(ScreenDirection toward) =>
      ScreenWay(toward: toward, loop: loop, loopScreens: loopScreens);

  /// This way with the repeating [tile] for [screens] screens (default: the current count, at
  /// least one), or without a loop for a null [tile].
  ScreenWay withTile(ScreenBase? tile, {int? screens}) => tile == null
      ? ScreenWay(toward: toward)
      : ScreenWay(
          toward: toward,
          loop: [tile],
          loopScreens: screens ?? (loopScreens == 0 ? 1 : loopScreens));
}

/// The path of [screens] with the screen at [from] moved to [to]: the screens change places,
/// the ways stay where they are (the path keeps its shape; the first screen has none).
List<StageScreen> screensMoved(List<StageScreen> screens, int from, int to) {
  final ways = [for (final s in screens) s.way];
  final moved = [...screens];
  moved.insert(to, moved.removeAt(from));
  return [for (final (i, s) in moved.indexed) s.withWay(ways[i])];
}

/// The path of [screens] without the screen at [index]: the next screen keeps its way in (from
/// the screen before the removed one); removing the first makes the next one first (no way).
List<StageScreen> screensWithout(List<StageScreen> screens, int index) {
  final rest = [...screens]..removeAt(index);
  if (index == 0 && rest.isNotEmpty) rest[0] = rest[0].withWay(null);
  return rest;
}

/// A figure placed on a screen, with the conventions of the script's `BackdropItem`: [x] is
/// its centre and [y] its foot line (0..1 of the stage), [scale] relative to the base figure
/// height. It carries its own role, name, description and tags, scoped to the stage set.
final class PlacedFigure {
  /// A new figure gets a random [id]. Normalizes [name], [description] and [tags]. Throws an
  /// [ArgumentError] when [x] or [y] is outside 0..1 or [scale] outside the range of a live
  /// ([StageSetLimits.minLiveScale]..[StageSetLimits.maxLiveScale]) or a flattened figure
  /// ([StageSetLimits.minFlatScale]..[StageSetLimits.maxFlatScale]).
  PlacedFigure({
    PlacedFigureId? id,
    required this.figure,
    required this.x,
    required this.y,
    this.scale = 1.0,
    this.facing = Facing.right,
    required this.role,
    required this.makesSounds,
    String? name,
    String? description,
    Iterable<String> tags = const [],
    Random? random,
  })  : id = id ?? PlacedFigureId(newStageSetId(random)),
        name = normalizeStageText(name, StageSetLimits.maxNameLength),
        description = normalizeStageText(
            description, StageSetLimits.maxDescriptionLength),
        tags = normalizeTags(tags) {
    if (!(x >= 0 && x <= 1) || !(y >= 0 && y <= 1)) {
      throw ArgumentError('A placed figure lies on the stage (0..1): ($x, $y)');
    }
    final (min, max) = scaleRange(isLive);
    if (!(scale >= min && scale <= max)) {
      throw ArgumentError(
          'A ${isLive ? 'live' : 'flattened'} figure scale is $min..$max: $scale');
    }
  }

  /// A figure newly placed on a screen, with its starting [role] and [makesSounds] (the
  /// figure's default role, ADR-0015 amendment); [scale] is clamped to the range of the role.
  factory PlacedFigure.placed({
    PlacedFigureId? id,
    required FigureRef figure,
    required double x,
    required double y,
    double scale = 1.0,
    Facing facing = Facing.right,
    required StageRole role,
    required bool makesSounds,
    String? name,
    Random? random,
  }) {
    final (min, max) = scaleRange(role != StageRole.fixed || makesSounds);
    return PlacedFigure(
      id: id,
      figure: figure,
      x: x,
      y: y,
      scale: scale.clamp(min, max),
      facing: facing,
      role: role,
      makesSounds: makesSounds,
      name: name,
      random: random,
    );
  }

  final PlacedFigureId id;
  final FigureRef figure;
  final double x;
  final double y;
  final double scale;
  final Facing facing;
  final StageRole role;

  /// Speaks or makes sounds in a story (gets the speaker cue on stage).
  final bool makesSounds;
  final String? name;
  final String? description;
  final List<String> tags;

  /// Played as a layer of its own on stage (a cast member); otherwise painted into the screen's
  /// flat image.
  bool get isLive => role != StageRole.fixed || makesSounds;

  /// The scale range of a live or a flattened figure.
  static (double, double) scaleRange(bool live) => live
      ? (StageSetLimits.minLiveScale, StageSetLimits.maxLiveScale)
      : (StageSetLimits.minFlatScale, StageSetLimits.maxFlatScale);

  /// This figure with the given fields changed, keeping its [id]. A [name] or [description]
  /// of `''` clears it. The scale is clamped to the range of the resulting role (a figure that
  /// becomes live shrinks or grows into the script's range).
  PlacedFigure withChanges({
    double? x,
    double? y,
    double? scale,
    Facing? facing,
    StageRole? role,
    bool? makesSounds,
    String? name,
    String? description,
    Iterable<String>? tags,
  }) {
    final newRole = role ?? this.role;
    final sounds = makesSounds ?? this.makesSounds;
    final (min, max) = scaleRange(newRole != StageRole.fixed || sounds);
    return PlacedFigure(
      id: id,
      figure: figure,
      x: x ?? this.x,
      y: y ?? this.y,
      scale: (scale ?? this.scale).clamp(min, max),
      facing: facing ?? this.facing,
      role: newRole,
      makesSounds: sounds,
      name: name ?? this.name,
      description: description ?? this.description,
      tags: tags ?? this.tags,
    );
  }

  /// This figure with [role]: turning it into an actor switches [makesSounds] on, into a fixed
  /// or movable figure off (the family may switch it back).
  PlacedFigure withRole(StageRole role) =>
      withChanges(role: role, makesSounds: role == StageRole.actor);

  /// The same placement under a new id (for a copied stage set).
  PlacedFigure copied({Random? random}) => PlacedFigure(
        figure: figure,
        x: x,
        y: y,
        scale: scale,
        facing: facing,
        role: role,
        makesSounds: makesSounds,
        name: name,
        description: description,
        tags: tags,
        random: random,
      );
}
