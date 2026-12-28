// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings.dart'
    show
        BackgroundPlates,
        ChosenRemoved,
        DefaultRole,
        Drawing,
        Figure,
        FigureCatalog,
        FigureId,
        SetupFigure,
        StageFacing,
        containedInFlat,
        originalPlaces;
import 'package:kritzel_theater/features/stories/script/script.dart'
    show Facing, FigureRef;

import 'balance_figures.dart';
import 'stage_set.dart';
import 'stage_set_drafts.dart';
import 'stage_set_flats.dart';
import 'stage_set_library.dart';
import 'start_size.dart';

/// What the family chose for one picture: the new background [plate], the parts it paints out
/// ([takenOut]) and those parts placed as [takenOutFigures] places them.
typedef PlateChoice = ({
  Figure plate,
  Set<FigureId> takenOut,
  List<PlacedFigure> parts,
});

/// The role a library [figure] starts with when placed in a stage set: its default role (one to
/// one) and whether it makes sounds; a background plate is fixed and silent (ADR-0015 as amended
/// 2026-12-11).
({StageRole role, bool makesSounds}) startingRole(Figure figure) =>
    figure.plate != null
        ? (role: StageRole.fixed, makesSounds: false)
        : (
            role: switch (figure.defaultRole) {
              DefaultRole.actor => StageRole.actor,
              DefaultRole.movable => StageRole.movable,
              DefaultRole.fixed => StageRole.fixed,
            },
            makesSounds: figure.makesSounds,
          );

/// The [takenOut] ones of [cutOuts] (cut out of [drawing]) placed on a screen showing [drawing]
/// at their original places ([originalPlaces]; larger ones behind smaller ones), each with its
/// figure's default role and "makes sounds" ([startingRole]) and its name. A part whose default
/// role is fixed becomes movable: taking it out of the background means it should stay live
/// (ADR-0015 as amended 2026-12-11). Scales are clamped to the live range.
List<PlacedFigure> takenOutFigures(
    Drawing drawing, List<Figure> cutOuts, Set<FigureId> takenOut) {
  final chosen = [
    for (final f in cutOuts)
      if (takenOut.contains(f.id)) f
  ]..sort((a, b) =>
      (b.box.width * b.box.height).compareTo(a.box.width * a.box.height));
  final byId = {for (final f in chosen) f.id: f};
  return [
    for (final place
        in originalPlaces(drawing, chosen).take(StageSetLimits.maxFigures))
      _placed(byId[place.figure]!, place),
  ];
}

/// [parts] (placed from [cutOuts] on a screen showing [plate]) balanced ([balancePlacedFigures],
/// plan figure-balancing): the picture is [plate]'s rectangle on the stage (`drawings`' one
/// contain rule, [containedInFlat]), a part's aspect its cut-out's box, and the figures of [huge]
/// (by library id) may stand taller. Where a figure was drawn stays the drawing's fact
/// (`originalPlace`); how big it stands on the stage is the stage set's.
List<PlacedFigure> balancedParts(
    Figure plate, List<Figure> cutOuts, List<PlacedFigure> parts,
    {Set<FigureId> huge = const {}}) {
  final boxes = {for (final f in cutOuts) f.id.value: f.box};
  return balancePlacedFigures(
    parts,
    containedInFlat(plate.box.width, plate.box.height),
    aspectOf: (p) => switch (boxes[p.figure.id]) {
      final box? when box.width > 0 && box.height > 0 => box.width / box.height,
      _ => null,
    },
    hugeOf: (p) => huge.contains(FigureId(p.figure.id)),
  );
}

PlacedFigure _placed(Figure figure, SetupFigure place) {
  final (:role, :makesSounds) = startingRole(figure);
  return PlacedFigure.placed(
    figure: FigureRef(figure.id.value),
    x: place.x,
    y: place.y,
    scale: place.scale,
    facing: place.facing == StageFacing.left ? Facing.left : Facing.right,
    role: role == StageRole.fixed ? StageRole.movable : role,
    makesSounds: makesSounds,
    name: figure.name,
  );
}

/// The background plate of a picture couldn't be made ([StageSetFromPictures.choose]).
final class PlateNotMade implements Exception {
  const PlateNotMade();
}

/// What [StageSetFromPictures.save] did: the stored stage set and whether a flat image failed
/// (it is painted again on first use).
typedef SavedStageSet = ({StageSet stageSet, bool flatsFailed});

/// The core of "Make a stage set from pictures" as a use case (ADR-0002 amendment, ADR-0015
/// note), without a screen: per picture a [PlateChoice] from the parts taken out ([choose]),
/// stage set drafts from the choices and the AI scan's hints ([draft]: one screen per picture,
/// joined by ways to the right; or one stage set per picture), and the save with its flat
/// images ([save]).
///
/// `makeStageSetFromImages`, the from-image screen's "Next" and the stage set editor's save call
/// it; the one-tap chain (plan one-tap-story) calls it without screens.
final class StageSetFromPictures {
  const StageSetFromPictures({
    required FigureCatalog figures,
    required BackgroundPlates plates,
    required StageSetLibrary stageSets,
    required StageSetFlats flats,
  })  : _figures = figures,
        _plates = plates,
        _stageSets = stageSets,
        _flats = flats;

  final FigureCatalog _figures;
  final BackgroundPlates _plates;
  final StageSetLibrary _stageSets;
  final StageSetFlats _flats;

  /// The background plate of [drawing] with the [takenOut] ones of its [cutOuts] painted out
  /// ([BackgroundPlates.makePlate]; the whole image when nothing is taken out), and the parts it
  /// painted out placed at their original places ([takenOutFigures]) and balanced
  /// ([balancedParts]; a `huge` size class from the AI scan's description may stand taller); a
  /// part without a mask stays in the image. Throws [PlateNotMade] when the plate can't be made.
  Future<PlateChoice> choose(
      Drawing drawing, List<Figure> cutOuts, Set<FigureId> takenOut) async {
    Figure? plate;
    try {
      plate = await _plates.makePlate(drawing.id, takenOut);
    } on Object {
      plate = null;
    }
    if (plate == null) throw const PlateNotMade();
    final Set<FigureId> painted;
    switch (plate.plate) {
      case ChosenRemoved(:final removed):
        painted = removed;
      default:
        painted = {
          for (final id in takenOut)
            if (await _hasMask(id)) id
        };
    }
    final parts = takenOutFigures(drawing, cutOuts, painted);
    return (
      plate: plate,
      takenOut: painted,
      parts: balancedParts(plate, cutOuts, parts,
          huge: await hugeFigures(_figures, parts)),
    );
  }

  /// The library ids of [parts] whose AI scan's size class is `huge`; one whose description
  /// can't be read counts as not huge.
  static Future<Set<FigureId>> hugeFigures(
      FigureCatalog figures, List<PlacedFigure> parts) async {
    final huge = <FigureId>{};
    for (final part in parts) {
      final id = FigureId(part.figure.id);
      try {
        final size =
            (await figures.figureMetadata(id))?.description?.sizeClass?.name;
        if (startSizeOf(size) == StartSize.huge) huge.add(id);
      } on Object {
        // Not huge.
      }
    }
    return huge;
  }

  Future<bool> _hasMask(FigureId id) async {
    try {
      return await _figures.hasMask(id);
    } on Object {
      return false;
    }
  }

  /// Stage set drafts from [choices] (in picture order) and the pictures' [hints] (same order,
  /// null for a picture without one), made at [now]: one stage set with one screen per choice,
  /// joined by ways to the right, with the first hinted title and setting
  /// ([draftTitleAndSetting]); with [onePerPhoto] one stage set per choice with its own hint's
  /// title and setting. New ids; nothing is stored.
  List<StageSet> draft(List<PlateChoice> choices,
      {List<DraftHint<FigureId>?> hints = const [],
      bool onePerPhoto = false,
      required DateTime now}) {
    DraftHint<FigureId>? hintOf(int i) => i < hints.length ? hints[i] : null;
    StageScreen screenOf(PlateChoice choice, {required bool first}) =>
        StageScreen(
          base: PlateScreenBase(FigureRef(choice.plate.id.value)),
          figures: choice.parts,
          way: first ? null : ScreenWay(toward: ScreenDirection.right),
        );
    if (onePerPhoto) {
      return [
        for (final (i, choice) in choices.indexed)
          StageSet(
            id: StageSetId(newStageSetId()),
            title: hintOf(i)?.title,
            setting: hintOf(i)?.setting,
            screens: [screenOf(choice, first: true)],
            createdAt: now,
            updatedAt: now,
          ),
      ];
    }
    if (choices.isEmpty) return const [];
    final (:title, :setting) = draftTitleAndSetting(
        [for (var i = 0; i < choices.length; i++) hintOf(i)]);
    return [
      StageSet(
        id: StageSetId(newStageSetId()),
        title: title,
        setting: setting,
        screens: [
          for (final (i, choice) in choices.indexed)
            screenOf(choice, first: i == 0),
        ],
        createdAt: now,
        updatedAt: now,
      ),
    ];
  }

  /// Stores [stageSet], then paints each screen's flat and tile images, each on its own (one
  /// that fails doesn't keep the others from being painted; it is painted again on first use).
  /// Throws when the store fails.
  Future<SavedStageSet> save(StageSet stageSet) async {
    final stored = await _stageSets.save(stageSet);
    var failed = false;
    for (final screen in stored.screens) {
      for (final paint in [_flats.flatOf, _flats.tileFlatOf]) {
        try {
          await paint(stored.id, screen);
        } on Object {
          failed = true;
        }
      }
    }
    return (stageSet: stored, flatsFailed: failed);
  }
}
