// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/field_row.dart';
import '../../../../core/widgets/roomy_title.dart';
import '../../../../core/widgets/leave_dialog.dart';
import '../domain/stage_set.dart';
import '../domain/stage_set_analysis.dart';
import '../domain/stage_set_changes.dart';
import '../domain/stage_set_library.dart';
import '../domain/screen_refs.dart';
import '../domain/stage_set_plates.dart';
import '../domain/stage_set_show.dart';
import '../domain/start_size.dart';
import 'add_scene_dialog.dart';
import 'background_figures.dart';
import 'stage_set_ai.dart';
import 'stage_set_canvas.dart';
import 'stage_set_from_image_screen.dart';
import 'show_stage.dart';
import 'stage_set_path.dart';
import 'stage_set_users.dart';
import 'stage_sets_providers.dart';

/// The paper fills offered for a stage set's base.
enum PaperPreset {
  paper(Fill.paper),
  sky(GradientFill(topArgb: 0xFF7EC8F2, bottomArgb: 0xFFE8F6FF)),
  night(GradientFill(topArgb: 0xFF0E1A3A, bottomArgb: 0xFF2E3F72)),
  grass(GradientFill(topArgb: 0xFFBFE6FF, bottomArgb: 0xFF7DBE5A)),
  sand(GradientFill(topArgb: 0xFFBFE6FF, bottomArgb: 0xFFE9CF8E));

  const PaperPreset(this.fill);

  final Fill fill;

  String label(AppLocalizations l10n) => switch (this) {
        paper => l10n.fillPaper,
        sky => l10n.fillSky,
        night => l10n.fillNight,
        grass => l10n.fillGrass,
        sand => l10n.fillSand,
      };

  bool matches(Fill other) => switch ((fill, other)) {
        (SolidFill(argb: final a), SolidFill(argb: final b)) => a == b,
        (
          GradientFill(topArgb: final t1, bottomArgb: final b1),
          GradientFill(topArgb: final t2, bottomArgb: final b2)
        ) =>
          t1 == t2 && b1 == b2,
        _ => false,
      };
}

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

/// The scale [figure] starts at when placed from the figure chooser (plan stage-set-drafts,
/// Decision 3): [placedStartScale] with its size class; 1 without one or when its description
/// can't be read.
Future<double> startScaleOf(FigureCatalog library, Figure figure,
    {required bool live}) async {
  final plate = figure.plate != null;
  String? size;
  if (!plate) {
    try {
      size = (await library.figureMetadata(figure.id))
          ?.description
          ?.sizeClass
          ?.name;
    } on Object {
      size = null;
    }
  }
  return placedStartScale(
      plate: plate,
      sizeClass: size,
      baseHeightShare: StageFrame.figureHeightShare,
      live: live);
}

/// The stage set editor (ADR-0015): a row of up to six screens on a path ([StageSetPath]: add
/// a screen to the left or right, move it earlier or later, delete it; each way in may pass a
/// repeating tile, [showWaySheet]), each with a base (a paper fill or a background plate) and
/// placed figures (drag, pinch, tap to flip, to front or back, remove). The selected figure
/// gets a role (fixed, movable, actor), "speaks / makes sounds", a name, a description and
/// tags; the stage set a title and a setting. "Play through" plays the draft in the theater
/// (through [ShowStage]). Saving stores it and paints its flat images; when stories play a scene
/// the save changes, it first asks "Overwrite" or "Save as a new copy" (ADR-0022, Decision 10: the
/// copy is the edited version under a new name, the stories keep the original).
///
/// [stageSet]: edit it (or, with [copy], start a new stage set from it). Otherwise a new one on
/// paper. A plate base made from an image offers "Change what stays" (ADR-0015), which reopens
/// [StageSetFromImageScreen] and swaps in a new plate.
///
/// Plate lifetime ([PlateTidier]): a [ChosenRemoved] plate made for this editor ([madePlates], or
/// by "Change what stays") is deleted when the editor is left without saving, and when "Change
/// what stays" replaces it; any other plate "Change what stays" replaces is deleted only after a
/// save, each time only if no stored stage set shows it. An automatic plate
/// ([AllCutOutsRemoved]) is never deleted here.
class StageSetEditorScreen extends ConsumerStatefulWidget {
  const StageSetEditorScreen(
      {super.key,
      this.stageSet,
      this.copy = false,
      this.showDescription = false})
      : fromImage = false,
        madePlates = const {};

  /// A new, unsaved stage set made from images ([makeStageSetFromImages]): [draft] with its
  /// plate bases; [madePlates] are those plates that were made for it (deleted if left unsaved).
  const StageSetEditorScreen.fromImage(
      {super.key, required StageSet draft, this.madePlates = const {}})
      : stageSet = draft,
        copy = false,
        showDescription = false,
        fromImage = true;

  final StageSet? stageSet;
  final bool copy;

  /// Opens scrolled to the described fields (title, setting, description, tags): "Check the
  /// results" after the AI described the stage set (exploration U22).
  final bool showDescription;

  /// The stage set is a new draft from an image, not stored yet.
  final bool fromImage;

  /// Plates made for this draft, deleted again if the editor is left without saving.
  final Set<FigureId> madePlates;

  @override
  ConsumerState<StageSetEditorScreen> createState() =>
      _StageSetEditorScreenState();
}

typedef _Data = ({
  List<Drawing> drawings,
  List<Figure> figures,
  List<TagCount> tags,

  /// The titles of the drawings figures can be added from (the AI's or the family's).
  Map<DrawingId, String> titles,
});

class _StageSetEditorScreenState extends ConsumerState<StageSetEditorScreen> {
  late final FigureCatalog _library = ref.read(figureCatalogProvider);
  late final StageSetLibrary _stageSets = ref.read(stageSetLibraryProvider);
  late final PlateTidier _tidier = ref.read(plateTidierProvider);
  late final ResourceUsage _usage = ref.read(stageSetUsageProvider);
  late final StageSet? _source = widget.stageSet == null
      ? null
      : widget.copy
          ? widget.stageSet!
              .copied(StageSetId(newStageSetId()), now: DateTime.now().toUtc())
          : widget.stageSet;
  late final TextEditingController _title =
      TextEditingController(text: _source?.title ?? '');
  late final TextEditingController _setting =
      TextEditingController(text: _source?.setting ?? '');

  /// The screens of the draft in path order, and the one being edited.
  late final List<StageScreen> _screens = [
    ...?_source?.screens,
    if (_source == null) StageScreen(base: PaperPreset.grass.fill.toBase()),
  ];
  int _current = 0;
  int? _selected;
  DrawingId? _drawingFilter;
  String? _tagFilter;
  double _gestureStartScale = 1;
  bool _saving = false;

  /// A save waits for the family's answer to "Stories play this stage set" (no spinner).
  bool _asking = false;
  bool _saved = false;
  bool _changingPlate = false;
  bool _playing = false;
  _Data? _data;

  StageScreen get _screen => _screens[_current];
  set _screen(StageScreen screen) => _screens[_current] = screen;

  /// Plates made while this editor is open (deleted if it is left unsaved, unless in use).
  late final Set<FigureId> _made = {...widget.madePlates};

  /// Plates replaced by "Change what stays" that this editor did not make (deleted after saving,
  /// unless in use).
  final Set<FigureId> _replaced = {};

  bool get _editing =>
      widget.stageSet != null && !widget.copy && !widget.fromImage;

  /// The draft as first shown, to tell whether leaving loses changes.
  late final List<StageScreen> _initialScreens = List.unmodifiable(_screens);
  late String _initialTitle = _title.text;
  late String _initialSetting = _setting.text;
  bool _textChanged = false;

  /// The stored stage set's description and the AI's last analysis (plan stage-set-drafts);
  /// null for a new stage set, a copy, or one without any.
  StoredStageSetDescription? _stored;

  /// The fields whose last change here was a redo: their undo is offered again (plan
  /// exploration-fixes, Decision 4).
  final _redone = <StageSetField>{};

  /// The description's text field.
  late final FieldText _summary = FieldText(null);
  bool _describing = false;

  /// Leaving now would lose something: a draft from an image (its parts were chosen already),
  /// or any change to the title, the setting or the screens.
  bool get _changed =>
      !_saved &&
      (widget.fromImage ||
          _textChanged ||
          !sameScreens(_screens, _initialScreens));

  void _onText() {
    final changed =
        _title.text != _initialTitle || _setting.text != _initialSetting;
    // With a description, every change rebuilds: the title's and setting's undo follow the text.
    if (changed != _textChanged || _stored != null) {
      setState(() => _textChanged = changed);
    }
  }

  @override
  void initState() {
    super.initState();
    // Needed after the editor is gone (plates are tidied up on leaving).
    _library;
    _stageSets;
    _tidier;
    _usage;
    _initialScreens;
    _initialTitle;
    _initialSetting;
    _title.addListener(_onText);
    _setting.addListener(_onText);
    _load();
  }

  /// Back with unsaved changes: save (which leaves), discard and leave, or stay.
  Future<void> _confirmLeave() async {
    // Still loading: a save now would drop the placed figures (they are checked against the
    // library); back works again once the editor shows.
    if (_saving || _data == null) return;
    final l10n = AppLocalizations.of(context);
    final choice = await askToLeave(context,
        title: l10n.stageSetLeaveTitle,
        message: l10n.stageSetLeaveMessage,
        keyPrefix: 'stageSetLeave');
    if (!mounted) return;
    switch (choice) {
      case LeaveChoice.save:
        await _save();
      case LeaveChoice.discard:
        // Plates made here are tidied up in dispose.
        Navigator.of(context).pop();
      case LeaveChoice.cancel:
        break;
    }
  }

  Future<void> _load() async {
    final drawings = await _library.drawings();
    final figures = await _library.figures(withPlates: true);
    final data = (
      drawings: drawings,
      figures: figures,
      tags: await _library.allTags(),
      titles: await _titles(_figureDrawings(drawings, figures)),
    );
    final stored = _editing ? await _readDescription() : null;
    if (!mounted) return;
    _summary.show(stored?.description.summary);
    final first = _data == null;
    setState(() {
      _data = data;
      _stored = stored;
    });
    if (first && widget.showDescription) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final fields = _describedFields.currentContext;
        if (mounted && fields != null && fields.mounted) {
          Scrollable.ensureVisible(fields,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut);
        }
      });
    }
  }

  /// The scanned drawings that have figures to add (not only plates), newest first
  /// (exploration U27: a drawing without figures has no chip).
  static List<Drawing> _figureDrawings(
      List<Drawing> drawings, List<Figure> figures) {
    final withFigures = {
      for (final f in figures)
        if (f.plate == null) f.drawing
    };
    return [
      for (final d in scannedDrawings(drawings))
        if (withFigures.contains(d.id)) d
    ];
  }

  /// The titles of [drawings] that have one; a failed read shows none.
  Future<Map<DrawingId, String>> _titles(List<Drawing> drawings) async {
    final titles = <DrawingId, String>{};
    for (final d in drawings) {
      try {
        final title =
            (await _library.drawingMetadata(d.id))?.description?.title?.trim();
        if (title != null && title.isNotEmpty) titles[d.id] = title;
      } on Object {
        // Shown by its date.
      }
    }
    return titles;
  }

  /// The stored description; a failed read shows none.
  Future<StoredStageSetDescription?> _readDescription() async {
    try {
      return await _stageSets.description(_source!.id);
    } on Object {
      return null;
    }
  }

  @override
  void dispose() {
    // A save in flight tidies up itself when it ends.
    if (!_saved && !_saving && _made.isNotEmpty) {
      unawaited(_tidier.deleteUnused(_ids(_made)));
    }
    _title.dispose();
    _setting.dispose();
    _summary.dispose();
    _panelScroll.dispose();
    super.dispose();
  }

  /// The side panel's scroll; a new figure's settings sit at its top (usability review U11).
  final _panelScroll = ScrollController();

  /// The first described field (the title), scrolled to with [StageSetEditorScreen.showDescription].
  final _describedFields = GlobalKey();

  Map<FigureId, Figure> get _figures =>
      {for (final f in _data?.figures ?? const <Figure>[]) f.id: f};

  /// Placed figures whose library figure is gone, on every screen (dropped on save).
  int get _missing => _data == null
      ? 0
      : [for (final s in _screens) ...s.figures]
          .where((f) => !_figures.containsKey(FigureId(f.figure.id)))
          .length;

  /// The draft as a stage set (not stored).
  StageSet _draft() {
    final now = DateTime.now().toUtc();
    return StageSet(
      id: _source?.id ?? const StageSetId('draft'),
      title: _title.text,
      setting: _setting.text,
      screens: _screens,
      tags: _source?.tags ?? const [],
      createdAt: _source?.createdAt ?? now,
      updatedAt: now,
    );
  }

  /// The library figures every screen of the draft shows (a plate in use must not be deleted).
  Set<String> get _usedFigures => {for (final s in _screens) ...s.usedFigures};

  bool get _plateMissing => switch (_screen.base) {
        PlateScreenBase(:final plate) =>
          _data != null && !_figures.containsKey(FigureId(plate.id)),
        PaperScreenBase() => false,
      };

  void _setFigures(List<PlacedFigure> figures) =>
      setState(() => _screen = _screen.withChanges(figures: figures));

  /// Places [figure] in the middle of the current screen, with its starting role and a start
  /// size from its size class ([startScaleOf]).
  Future<void> _add(Figure figure) async {
    if (_screen.figures.length >= StageSetLimits.maxFigures) return;
    final (:role, :makesSounds) = startingRole(figure);
    final scale = await startScaleOf(_library, figure,
        live: role != StageRole.fixed || makesSounds);
    if (!mounted || _screen.figures.length >= StageSetLimits.maxFigures) {
      return;
    }
    _setFigures([
      ..._screen.figures,
      PlacedFigure.placed(
        figure: FigureRef(figure.id.value),
        x: 0.5,
        y: 0.8,
        scale: scale,
        facing: figure.orientation.drawnLook == StageFacing.left
            ? Facing.left
            : Facing.right,
        role: role,
        makesSounds: makesSounds,
        name: figure.name,
      ),
    ]);
    setState(() => _selected = _screen.figures.length - 1);
    // Its role and name are at the panel's top: show them.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _panelScroll.hasClients) {
        _panelScroll.animateTo(0,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  void _update(int index, PlacedFigure Function(PlacedFigure f) change) =>
      _setFigures([
        for (var i = 0; i < _screen.figures.length; i++)
          i == index ? change(_screen.figures[i]) : _screen.figures[i],
      ]);

  void _flip(int index) {
    _update(
        index,
        (f) => f.withChanges(
            facing: f.facing == Facing.left ? Facing.right : Facing.left));
    setState(() => _selected = index);
  }

  void _transform(int index, Offset moved, double scale) {
    _update(index, (f) {
      final (min, max) = PlacedFigure.scaleRange(f.isLive);
      return f.withChanges(
        x: (f.x + moved.dx).clamp(0.0, 1.0),
        y: (f.y + moved.dy).clamp(0.0, 1.0),
        scale: (_gestureStartScale * scale).clamp(min, max),
      );
    });
  }

  void _reorder({required bool toFront}) {
    final index = _selected;
    if (index == null) return;
    final figures = [..._screen.figures];
    final figure = figures.removeAt(index);
    if (toFront) {
      figures.add(figure);
    } else {
      figures.insert(0, figure);
    }
    _setFigures(figures);
    setState(() => _selected = toFront ? figures.length - 1 : 0);
  }

  void _remove() {
    final index = _selected;
    if (index == null) return;
    _setFigures([..._screen.figures]..removeAt(index));
    setState(() => _selected = null);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final figures = _figures;
    final now = DateTime.now().toUtc();
    // Placed figures whose library figure is gone are dropped (the note told how many).
    StageScreen living(StageScreen screen) => screen.withChanges(figures: [
          for (final f in screen.figures)
            if (figures.containsKey(FigureId(f.figure.id))) f
        ]);
    final screens = [for (final screen in _screens) living(screen)];
    final StageSet saved;
    try {
      final id = _source?.id ?? StageSetId(newStageSetId());
      // Tags are edited outside the editor (the tab's sheet) and saved at once: keep the stored
      // ones.
      final stored = await _stageSets.stageSet(id);
      var edited = StageSet(
        id: id,
        title: _title.text,
        setting: _setting.text,
        screens: screens,
        tags: stored?.tags ?? _source?.tags ?? const [],
        createdAt: _source?.createdAt ?? now,
        updatedAt: now,
      );
      if (_editing && stored != null) {
        switch (await _askUsed(stored, edited, living)) {
          case null:
            if (!mounted) {
              // Left while asking: as if left unsaved.
              await _tidier.deleteUnused(_ids(_made));
              return;
            }
            setState(() => _saving = false);
            return;
          case _UsedChoice(copyTitle: final title?):
            // The edited version as a new stage set; the stories keep the original.
            edited = edited
                .copied(StageSetId(newStageSetId()), now: now)
                .withChanges(title: title);
          case _UsedChoice():
            break;
        }
      }
      saved = await _stageSets.save(edited);
    } catch (_) {
      if (!mounted) {
        // Left while saving, and the save failed: as if left unsaved.
        await _tidier.deleteUnused(_ids(_made));
        return;
      }
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text(l10n.actionFailed)));
      return;
    }
    _saved = true;
    final flats = ref.read(stageSetFlatsProvider);
    if (_made.isNotEmpty || _replaced.isNotEmpty) {
      await _tidier.deleteUnused(_ids({..._made, ..._replaced}));
    }
    // Each image on its own: one that fails doesn't keep the others from being painted.
    var failed = false;
    for (final screen in saved.screens) {
      for (final paint in [flats.flatOf, flats.tileFlatOf]) {
        try {
          await paint(saved.id, screen);
        } catch (_) {
          // The stage set is saved; this image is painted again on first use.
          failed = true;
        }
      }
    }
    if (failed) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.actionFailed)));
    }
    if (mounted) Navigator.of(context).pop(saved);
  }

  /// When stories play a screen of [stored] that [edited] changes or drops: "Overwrite (N stories
  /// play the change)" or "Save as a new copy" with a new name (null: cancelled). Without such
  /// stories (or for a change of only the title or setting) it doesn't ask: overwrite. The stored
  /// screens are compared after [living] (the figures still in the library), as the edited ones
  /// were saved: a figure deleted in the library is no change the family made here.
  Future<_UsedChoice?> _askUsed(StageSet stored, StageSet edited,
      StageScreen Function(StageScreen) living) async {
    final changed = [
      for (final id in changedScreens(stored, edited, living: living))
        ResourceRef(ResourceKind.screen, screenRefOf(stored.id, id).id),
    ];
    if (changed.isEmpty) return const _UsedChoice();
    final uses = await storiesUsing(_usage, changed);
    if (uses.isEmpty) return const _UsedChoice();
    if (!mounted) return null;
    setState(() => _asking = true);
    try {
      return await _askOverwriteOrCopy(edited, uses);
    } finally {
      if (mounted) setState(() => _asking = false);
    }
  }

  Future<_UsedChoice?> _askOverwriteOrCopy(
      StageSet edited, List<ResourceUse> uses) async {
    final l10n = AppLocalizations.of(context);
    final copy = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('stageSetUsedDialog'),
        title: Text(l10n.stageSetUsedTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.stageSetUsedMessage(uses.length)),
              const SizedBox(height: 8),
              Text(usedInDetail(l10n, uses)!,
                  key: const ValueKey('stageSetUsedBy')),
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('stageSetUsedCancel'),
            style: TextButton.styleFrom(minimumSize: const Size(0, 56)),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          OutlinedButton(
            key: const ValueKey('stageSetSaveAsCopy'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.stageSetSaveAsCopy),
          ),
          FilledButton(
            key: const ValueKey('stageSetOverwrite'),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.stageSetOverwrite(uses.length)),
          ),
        ],
      ),
    );
    if (copy == null) return null;
    if (!copy) return const _UsedChoice();
    if (!mounted) return null;
    final title = await askLibraryName(context, edited.title ?? '',
        label: l10n.stageSetTitle,
        maxLength: typedStageTextLimit(
            StageSetLimits.maxTypedNameLength, edited.title));
    return title == null ? null : _UsedChoice(copyTitle: title);
  }

  /// The plate base's figure if "Change what stays" applies to it: a plate with a recipe whose
  /// drawing still exists.
  Figure? _changeablePlate(_Data data) {
    final base = _screen.base;
    if (base is! PlateScreenBase) return null;
    final plate = _figures[FigureId(base.plate.id)];
    if (plate == null || plate.plate == null) return null;
    if (!data.drawings.any((d) => d.id == plate.drawing)) return null;
    return plate;
  }

  static Iterable<String> _ids(Iterable<FigureId> ids) =>
      [for (final id in ids) id.value];

  /// "Change what stays": reopens the choice of the parts taken out of [plate]'s drawing, then
  /// swaps the base to the new plate, adds the newly taken-out parts (not those placed already)
  /// and removes the placed parts that went back into the background.
  Future<void> _changeWhatStays(Figure plate) async {
    setState(() => _changingPlate = true);
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final choice = await Navigator.of(context).push<PlateChoice>(
          MaterialPageRoute(
              builder: (_) => StageSetFromImageScreen(
                  drawing: plate.drawing, current: plate.plate)));
      if (choice == null || !mounted) return;
      final newPlate = choice.plate;
      final swapped = newPlate.id != plate.id;
      if (swapped && newPlate.plate is ChosenRemoved) _made.add(newPlate.id);
      // The parts the old plate painted out.
      final before = switch (plate.plate) {
        ChosenRemoved(:final removed) => {for (final id in removed) id.value},
        _ => {
            for (final f in _data?.figures ?? const <Figure>[])
              if (f.drawing == plate.drawing && f.plate == null) f.id.value
          },
      };
      final after = {for (final id in choice.takenOut) id.value};
      // The new plate must be known to the canvas.
      await _load();
      if (!mounted) return;
      final kept = [
        for (final f in _screen.figures)
          if (!before.contains(f.figure.id) || after.contains(f.figure.id)) f
      ];
      final placed = {for (final f in kept) f.figure.id};
      final room = StageSetLimits.maxFigures - kept.length;
      final added = [
        for (final part in choice.parts)
          if (!placed.contains(part.figure.id)) part
      ].take(room < 0 ? 0 : room);
      setState(() {
        _screen = _screen.withChanges(
          base: PlateScreenBase(FigureRef(newPlate.id.value)),
          figures: [...kept, ...added],
        );
        _selected = null;
      });
      if (swapped) {
        if (_made.remove(plate.id)) {
          // Made here and not saved: gone at once unless a stored stage set shows it.
          await _tidier.deleteUnused([plate.id.value], alsoUsed: _usedFigures);
        } else {
          _replaced.add(plate.id);
        }
        if (mounted) await _load();
      }
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.actionFailed)));
    } finally {
      if (mounted) setState(() => _changingPlate = false);
    }
  }

  void _selectScreen(int index) => setState(() {
        _current = index;
        _selected = null;
      });

  /// "Add scene" ([showAddSceneDialog]): a scene after the current one, reached by a way toward
  /// the side chosen, on the current scene's base, a figure, or a plate made from an image with
  /// its taken-out parts placed; it becomes the current one. A plate made in the dialog is the
  /// editor's to tidy ([_made]).
  Future<void> _addScene(_Data data) async {
    final scene = await showAddSceneDialog(context,
        figures: data.figures, drawings: data.drawings);
    if (scene == null) return;
    if (scene case FromImage(:final choice)
        when choice.plate.plate is ChosenRemoved) {
      _made.add(choice.plate.id);
    }
    if (!mounted || _screens.length >= StageSetLimits.maxScreens) {
      if (!mounted && _made.isNotEmpty) {
        await _tidier.deleteUnused(_ids(_made));
      }
      return;
    }
    final way = ScreenWay(toward: scene.toward);
    final screen = switch (scene) {
      SameBackground() => StageScreen(base: _screen.base, way: way),
      FigureBackground(:final figure) => StageScreen(
          base: PlateScreenBase(FigureRef(figure.id.value)), way: way),
      FromImage(:final choice) => StageScreen(
          base: PlateScreenBase(FigureRef(choice.plate.id.value)),
          figures: choice.parts,
          way: way),
    };
    // A new plate must be known to the canvas.
    if (scene is FromImage) {
      final l10n = AppLocalizations.of(context);
      final messenger = ScaffoldMessenger.of(context);
      try {
        await _load();
      } catch (_) {
        // The plate stays in _made and is tidied like any other.
        messenger.showSnackBar(SnackBar(content: Text(l10n.actionFailed)));
        return;
      }
    }
    if (!mounted) return;
    setState(() {
      _screens.insert(_current + 1, screen);
      _current++;
      _selected = null;
    });
  }

  /// Moves the current screen [by] places along the path (the ways stay where they are).
  void _moveScreen(int by) {
    final to = _current + by;
    if (to < 0 || to >= _screens.length) return;
    setState(() {
      final moved = screensMoved(_screens, _current, to);
      _screens
        ..clear()
        ..addAll(moved);
      _current = to;
      _selected = null;
    });
  }

  /// Deletes the current screen after a confirmation (never the last one).
  Future<void> _deleteScreen() async {
    if (_screens.length <= 1) return;
    final l10n = AppLocalizations.of(context);
    // The stories that play it play paper there once the change is saved (ADR-0022).
    final source = _source;
    final uses = _editing && source != null
        ? await storiesUsing(_usage, [
            ResourceRef(
                ResourceKind.screen, screenRefOf(source.id, _screen.id).id)
          ])
        : const <ResourceUse>[];
    if (!mounted) return;
    final detail = usedInDetail(l10n, uses);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.stageSetDeleteScreenQuestion),
            if (detail != null) ...[
              const SizedBox(height: 8),
              Text(detail, key: const ValueKey('stageSetDeleteScreenUsedBy')),
            ],
          ],
        ),
        actions: [
          TextButton(
            key: const ValueKey('stageSetDeleteScreenCancel'),
            style: TextButton.styleFrom(minimumSize: const Size(0, 56)),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            key: const ValueKey('stageSetDeleteScreenConfirm'),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      final rest = screensWithout(_screens, _current);
      _screens
        ..clear()
        ..addAll(rest);
      _current = _current.clamp(0, _screens.length - 1);
      _selected = null;
    });
  }

  /// Edits the way into the screen at [index] in its sheet; changes apply at once.
  Future<void> _editWay(int index, _Data data) async {
    final way = _screens[index].way;
    if (way == null) return;
    await showWaySheet(
      context,
      way: way,
      figures: data.figures,
      onChanged: (way) =>
          setState(() => _screens[index] = _screens[index].withWay(way)),
    );
  }

  /// Plays the draft through in the theater (painted for this show; nothing is saved).
  Future<void> _playThrough() async {
    setState(() => _playing = true);
    final figures = _figures;
    try {
      await ref.read(showStageProvider).playStageSet(context, _draft(),
          available: (f) => figures.containsKey(FigureId(f.id)), stored: false);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppLocalizations.of(context).actionFailed)));
      }
    } finally {
      if (mounted) setState(() => _playing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final data = _data;
    final bar = roomyTitle(
        context, Text(_editing ? l10n.stageSetEdit : l10n.stageSetNew));
    return PopScope<Object?>(
      canPop: !_changed,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: bar.title,
          bottom: bar.bottom,
          actions: [
            IconButton(
              key: const ValueKey('stageSetPlayThrough'),
              iconSize: 32,
              constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
              tooltip: l10n.stageSetPlayThrough,
              onPressed:
                  data == null || _saving || _playing ? null : _playThrough,
              icon: _playing
                  ? const SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(
                          key: ValueKey('stageSetPlaying'), strokeWidth: 2))
                  : const Icon(Icons.play_circle),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton.icon(
                key: const ValueKey('stageSetSave'),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
                onPressed: data == null || _saving ? null : _save,
                icon: _saving && !_asking
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.check),
                label: Text(l10n.composerSave),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: data == null
              ? const Center(child: CircularProgressIndicator())
              : LayoutBuilder(builder: (context, constraints) {
                  final canvas = _canvas();
                  final path = StageSetPath(
                    key: const ValueKey('stageSetPath'),
                    screens: _screens,
                    current: _current,
                    figures: _figures,
                    onSelect: _selectScreen,
                    onWay: (index) => _editWay(index, data),
                    onAdd: _screens.length < StageSetLimits.maxScreens
                        ? () => _addScene(data)
                        : null,
                  );
                  final panel = _panel(context, data);
                  // The keyboard doesn't count: on a phone in portrait it leaves less height
                  // than width, and turning to the wide layout would rebuild the field being
                  // typed into, which loses its focus and closes the keyboard again. Its
                  // height is read above the Scaffold, which takes it out of its body.
                  final keyboard = MediaQuery.viewInsetsOf(this.context).bottom;
                  final height = constraints.maxHeight + keyboard;
                  // Tablet or landscape: the path under the canvas, the panel beside them.
                  if (constraints.maxWidth > height) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                            flex: 3,
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(children: [
                                Expanded(child: Center(child: canvas)),
                                const SizedBox(height: 8),
                                path,
                              ]),
                            )),
                        Expanded(flex: 2, child: panel),
                      ],
                    );
                  }
                  // Phone portrait: the path scrolls sideways above the panel. While the
                  // keyboard is open only the panel shows (the canvas and the path kept, so
                  // nothing is rebuilt): above the keyboard of a small phone or at a large
                  // text size they would leave the field no room.
                  final typing = keyboard > 0;
                  return Column(children: [
                    Visibility(
                        visible: !typing,
                        maintainState: true,
                        child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                            child: canvas)),
                    Visibility(
                        visible: !typing,
                        maintainState: true,
                        child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: path)),
                    Expanded(child: panel),
                  ]);
                }),
        ),
      ),
    );
  }

  Widget _canvas() => AspectRatio(
        key: const ValueKey('stageSetCanvas'),
        aspectRatio: StageFrame.aspectRatio,
        child: GestureDetector(
          onTap: () => setState(() => _selected = null),
          child: StageSetCanvas(
            screen: _screen,
            figures: _figures,
            selected: _selected,
            onFigureTap: _flip,
            onFigureTransformStart: (index) {
              _gestureStartScale = _screen.figures[index].scale;
              setState(() => _selected = index);
            },
            onFigureTransform: _transform,
          ),
        ),
      );

  Widget _panel(BuildContext context, _Data data) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final selected = _selected;
    // Distinct live figures over all screens (the same figure on two screens is one role).
    final roles = stageSetCasting(_draft(),
        available: (f) => _figures.containsKey(FigureId(f.id))).roles;
    // A column (not a lazy list): every element stays reachable.
    return SingleChildScrollView(
      key: const ValueKey('stageSetPanel'),
      controller: _panelScroll,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_missing > 0)
            _note(l10n.stageSetMissingFigures(_missing), 'stageSetMissing'),
          if (_plateMissing)
            _note(l10n.stageSetMissingPlate, 'stageSetMissingPlate'),
          if (roles > ScriptLimits.maxCharacters)
            _note(l10n.stageSetCastHint, 'stageSetCastHint'),
          // The selected figure first, then adding figures, the background, the scene and
          // the stage set's own fields (usability review U11).
          if (_screen.figures.isNotEmpty) ...[
            Text(l10n.composerHint, style: textTheme.bodyMedium),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                key: const ValueKey('stageSetFront'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
                onPressed:
                    selected == null ? null : () => _reorder(toFront: true),
                icon: const Icon(Icons.flip_to_front),
                label: Text(l10n.composerFront),
              ),
              OutlinedButton.icon(
                key: const ValueKey('stageSetBack'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
                onPressed:
                    selected == null ? null : () => _reorder(toFront: false),
                icon: const Icon(Icons.flip_to_back),
                label: Text(l10n.composerBack),
              ),
              OutlinedButton.icon(
                key: const ValueKey('stageSetRemove'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
                onPressed: selected == null ? null : _remove,
                icon: const Icon(Icons.remove_circle_outline),
                label: Text(l10n.composerRemove),
              ),
            ]),
            if (selected != null && selected < _screen.figures.length)
              _FigurePanel(
                key: ValueKey(
                    'stageSetFigurePanel-${_screen.figures[selected].id.value}'),
                figure: _screen.figures[selected],
                suggestions: data.tags,
                onChanged: (change) => _update(selected, change),
              ),
            const SizedBox(height: 16),
          ],
          Text(l10n.stageSetAddFigures, style: textTheme.titleMedium),
          const SizedBox(height: 8),
          _figurePicker(context, data),
          const SizedBox(height: 16),
          Text(l10n.stageSetBase, style: textTheme.titleMedium),
          const SizedBox(height: 8),
          _basePicker(context, data),
          const SizedBox(height: 16),
          if (_screens.length > 1) ...[
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                key: const ValueKey('stageSetMoveEarlier'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
                onPressed: _current > 0 ? () => _moveScreen(-1) : null,
                icon: const Icon(Icons.arrow_back),
                label: Text(l10n.stageSetMoveEarlier),
              ),
              OutlinedButton.icon(
                key: const ValueKey('stageSetMoveLater'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
                onPressed: _current < _screens.length - 1
                    ? () => _moveScreen(1)
                    : null,
                icon: const Icon(Icons.arrow_forward),
                label: Text(l10n.stageSetMoveLater),
              ),
              OutlinedButton.icon(
                key: const ValueKey('stageSetDeleteScreen'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
                onPressed: _deleteScreen,
                icon: const Icon(Icons.delete_outline),
                label: Text(l10n.stageSetDeleteScreen),
              ),
            ]),
            const SizedBox(height: 12),
          ],
          FieldRow(
            key: _describedFields,
            id: 'stageSetTitle',
            label: l10n.stageSetTitle,
            onUndo: _undoFor(StageSetField.title, _title.text),
            onRedo: _redoFor(StageSetField.title, _title.text),
            child: TextField(
              key: const ValueKey('stageSetTitle'),
              controller: _title,
              maxLength: typedStageTextLimit(
                  StageSetLimits.maxTypedNameLength, _initialTitle),
              decoration: InputDecoration(hintText: l10n.aiFieldEmpty),
            ),
          ),
          FieldRow(
            id: 'stageSetSetting',
            label: l10n.stageSetSetting,
            onUndo: _undoFor(StageSetField.setting, _setting.text),
            onRedo: _redoFor(StageSetField.setting, _setting.text),
            child: TextField(
              key: const ValueKey('stageSetSetting'),
              controller: _setting,
              maxLength: typedStageTextLimit(
                  StageSetLimits.maxTypedSettingLength, _initialSetting),
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(hintText: l10n.aiFieldEmpty),
            ),
          ),
          if (_editing) ..._describeRows(context),
        ],
      ),
    );
  }

  /// The undo of [field] while it still holds the AI's value ([typed]: the editor's text for
  /// the title and the setting); null otherwise.
  VoidCallback? _undoFor(StageSetField field, Object? typed) {
    final stored = _stored;
    if (stored == null || _describing) return null;
    return stored.canUndo(field, _currentOf(typed),
            afterRedo: _redone.contains(field))
        ? () => _rewrite(field, redo: false)
        : null;
  }

  /// The redo of [field] after an undo, while it holds the value from before the AI (plan
  /// exploration-fixes, Decision 4); null otherwise.
  VoidCallback? _redoFor(StageSetField field, Object? typed) {
    final stored = _stored;
    if (stored == null || _describing) return null;
    return stored.canRedo(field, _currentOf(typed))
        ? () => _rewrite(field, redo: true)
        : null;
  }

  /// [typed] as a field value (the editor's text: trimmed, empty is none).
  static Object? _currentOf(Object? typed) => switch (typed) {
        final String text => text.trim().isEmpty ? null : text.trim(),
        final other => other,
      };

  /// Undoes [field] back to its value before the AI, or with [redo] puts the AI's value back,
  /// written at once as the family's.
  Future<void> _rewrite(StageSetField field, {required bool redo}) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    try {
      final (:set, :stored) = redo
          ? await _stageSets.redoAnalysis(_source!.id, field)
          : await _stageSets.undoAnalysis(_source!.id, field,
              afterRedo: _redone.contains(field));
      if (!mounted) return;
      redo ? _redone.add(field) : _redone.remove(field);
      _stored = stored;
      _showStored(set, field);
      _summary.show(stored?.description.summary);
      setState(() {});
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(l10n.actionFailed)));
    }
  }

  /// Shows the stored [set]'s title or setting ([only]: just that one; null: both) as saved.
  void _showStored(StageSet set, [StageSetField? only]) {
    if (only == null || only == StageSetField.title) {
      _initialTitle = set.title ?? '';
      _title.text = _initialTitle;
    }
    if (only == null || only == StageSetField.setting) {
      _initialSetting = set.setting ?? '';
      _setting.text = _initialSetting;
    }
    _onText();
  }

  /// The family's edit of the description, written at once.
  Future<void> _saveSummary() async {
    final change = _summary.takeChange();
    if (change == null) return;
    await _editDescription(summary: () => change.isEmpty ? null : change);
  }

  Future<void> _editDescription(
      {String? Function()? summary, TagSet? tags}) async {
    // The family's own edit: no longer a redo.
    if (summary != null) _redone.remove(StageSetField.summary);
    if (tags != null) _redone.remove(StageSetField.tags);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final before = _stored;
    try {
      final stored = await _stageSets.editDescription(_source!.id,
          summary: summary, tags: tags);
      if (mounted) setState(() => _stored = stored);
    } on Object {
      if (!mounted) return;
      _summary.show(before?.description.summary);
      setState(() {});
      messenger.showSnackBar(SnackBar(content: Text(l10n.actionFailed)));
    }
  }

  /// "Let the AI describe this stage set" from the editor: only for the stored stage set
  /// without unsaved changes (what is sent is what is stored); afterwards the editor shows the
  /// stored title, setting and description.
  Future<void> _describe() async {
    final current = await _stageSets.stageSet(_source!.id);
    if (current == null || !mounted) return;
    setState(() => _describing = true);
    try {
      final described = await describeStageSetWithAi(context, ref, current,
          offerCheck: false);
      if (described == null || !mounted) return;
      _redone.clear();
      _stored = described.stored;
      _showStored(described.set);
      _summary.show(described.stored.description.summary);
      setState(() {});
    } finally {
      if (mounted) setState(() => _describing = false);
    }
  }

  /// The AI's rows of a stored stage set: the description and the AI's tags (each with an undo
  /// while it is the AI's), and "Let the AI describe this stage set".
  List<Widget> _describeRows(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final description = _stored?.description;
    return [
      FieldRow(
        id: 'stageSetSummary',
        label: l10n.descriptionLabel,
        onUndo: _undoFor(StageSetField.summary, description?.summary),
        onRedo: _redoFor(StageSetField.summary, description?.summary),
        child: FieldTextInput(
          inputKey: const ValueKey('stageSetSummary'),
          text: _summary,
          limit: StageSetLimits.maxTypedSettingLength,
          multiline: true,
          onSave: _saveSummary,
        ),
      ),
      FieldRow(
        id: 'stageSetAiTags',
        label: l10n.aiTagsLabel,
        onUndo: _undoFor(StageSetField.tags, description?.tags ?? TagSet.empty),
        onRedo: _redoFor(StageSetField.tags, description?.tags ?? TagSet.empty),
        child: AiTagChips(
          tags: description?.tags ?? TagSet.empty,
          onChanged: (tags) => _editDescription(tags: tags),
        ),
      ),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        key: const ValueKey('stageSetDescribeAi'),
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
        onPressed: _changed || _describing || _saving ? null : _describe,
        icon: const Icon(Icons.auto_awesome),
        label: Text(l10n.stageSetDescribe),
      ),
      if (_changed)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(l10n.stageSetDescribeSaveFirst,
              key: const ValueKey('stageSetDescribeSaveFirst')),
        ),
    ];
  }

  Widget _note(String text, String key) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          const Icon(Icons.info_outline),
          const SizedBox(width: 8),
          Expanded(child: Text(text, key: ValueKey(key))),
        ]),
      );

  Widget _basePicker(BuildContext context, _Data data) {
    final l10n = AppLocalizations.of(context);
    final base = _screen.base;
    final changeable = _changeablePlate(data);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final preset in PaperPreset.values)
            ChoiceChip(
              key: ValueKey('stageSetPaper-${preset.name}'),
              label: Text(preset.label(l10n)),
              selected: base is PaperScreenBase && preset.matches(base.fill),
              onSelected: (_) => setState(() =>
                  _screen = _screen.withChanges(base: preset.fill.toBase())),
            ),
        ]),
        const SizedBox(height: 8),
        if (changeable != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton.icon(
              key: const ValueKey('stageSetChangeWhatStays'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
              onPressed: _changingPlate || _saving
                  ? null
                  : () => _changeWhatStays(changeable),
              icon: const Icon(Icons.content_cut),
              label: Text(l10n.stageSetChangeWhatStays),
            ),
          ),
        if (data.figures.isNotEmpty)
          BackgroundFigures(
            listKey: const ValueKey('stageSetPlates'),
            figures: data.figures,
            chosen: base is PlateScreenBase ? FigureId(base.plate.id) : null,
            onChoose: (figure) => setState(() => _screen = _screen.withChanges(
                base: PlateScreenBase(FigureRef(figure.id.value)))),
          ),
      ],
    );
  }

  Widget _figurePicker(BuildContext context, _Data data) {
    final l10n = AppLocalizations.of(context);
    final scanned = _figureDrawings(data.drawings, data.figures);
    final tags = data.tags;
    final offered = [
      for (final f in data.figures)
        if ((_drawingFilter == null || f.drawing == _drawingFilter) &&
            (_tagFilter == null ||
                f.tags
                    .any((t) => t.toLowerCase() == _tagFilter!.toLowerCase())))
          f
    ];
    final drawingLabels = drawingChipLabels(context, scanned);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          ChoiceChip(
            key: const ValueKey('stageSetFilter-all'),
            label: Text(l10n.composerAllDrawings),
            selected: _drawingFilter == null && _tagFilter == null,
            onSelected: (_) => setState(() {
              _drawingFilter = null;
              _tagFilter = null;
            }),
          ),
          // A drawing by its title (else its date) and a thumbnail big enough to recognise it
          // (exploration U27).
          for (final drawing in scanned)
            ChoiceChip(
              key: ValueKey('stageSetFilter-${drawing.id.value}'),
              label: Row(mainAxisSize: MainAxisSize.min, children: [
                SizedBox.square(
                    dimension: 48, child: DrawingThumbnail(drawing: drawing)),
                const SizedBox(width: 8),
                // Shrinks with an ellipsis where the panel is narrow (phone landscape beside a
                // notch).
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 200),
                    child: Text(
                        data.titles[drawing.id] ?? drawingLabels[drawing.id]!,
                        overflow: TextOverflow.ellipsis),
                  ),
                ),
              ]),
              selected: _drawingFilter == drawing.id,
              onSelected: (_) => setState(() {
                _drawingFilter = drawing.id;
                _tagFilter = null;
              }),
            ),
          for (final (:tag, count: _) in tags)
            ChoiceChip(
              key: ValueKey('stageSetFilter-tag-$tag'),
              avatar: const Icon(Icons.sell),
              label: Text(tag),
              selected: _tagFilter == tag,
              onSelected: (_) => setState(() {
                _tagFilter = tag;
                _drawingFilter = null;
              }),
            ),
        ]),
        const SizedBox(height: 8),
        if (data.figures.isEmpty)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(l10n.stageSetNoFigures,
                key: const ValueKey('stageSetNoFigures')),
          )
        else
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final figure in offered)
              FigureTile(
                key: ValueKey('stageSetAdd-${figure.id.value}'),
                figure: figure,
                chosen:
                    _screen.figures.any((f) => f.figure.id == figure.id.value),
                onTap: () => _add(figure),
              ),
          ]),
      ],
    );
  }
}

extension on Fill {
  ScreenBase toBase() => PaperScreenBase(this);
}

/// The selected placed figure: its role, "speaks / makes sounds", name, description and tags.
class _FigurePanel extends StatefulWidget {
  const _FigurePanel({
    super.key,
    required this.figure,
    required this.suggestions,
    required this.onChanged,
  });

  final PlacedFigure figure;
  final List<TagCount> suggestions;
  final void Function(PlacedFigure Function(PlacedFigure f) change) onChanged;

  @override
  State<_FigurePanel> createState() => _FigurePanelState();
}

class _FigurePanelState extends State<_FigurePanel> {
  late final _name = TextEditingController(text: widget.figure.name ?? '');
  late final _description =
      TextEditingController(text: widget.figure.description ?? '');

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final figure = widget.figure;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            for (final (role, icon, label) in [
              (StageRole.fixed, Icons.park, l10n.stageRoleFixed),
              (StageRole.movable, Icons.toys, l10n.stageRoleMovable),
              (StageRole.actor, Icons.emoji_people, l10n.stageRoleActor),
            ])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceTile(
                    key: ValueKey('stageRole-${role.name}'),
                    icon: icon,
                    label: label,
                    selected: figure.role == role,
                    compact: false,
                    onPressed: () => widget.onChanged((f) => f.withRole(role)),
                  ),
                ),
              ),
          ]),
          SwitchListTile(
            key: const ValueKey('stageSetMakesSounds'),
            contentPadding: EdgeInsets.zero,
            minTileHeight: 56,
            title: Text(l10n.stageSetMakesSounds),
            value: figure.makesSounds,
            onChanged: (on) =>
                widget.onChanged((f) => f.withChanges(makesSounds: on)),
          ),
          TextField(
            key: const ValueKey('stageSetFigureName'),
            controller: _name,
            maxLength: typedStageTextLimit(
                StageSetLimits.maxTypedNameLength, widget.figure.name),
            decoration: InputDecoration(labelText: l10n.stageSetFigureName),
            onChanged: (text) =>
                widget.onChanged((f) => f.withChanges(name: text)),
          ),
          TextField(
            key: const ValueKey('stageSetFigureDescription'),
            controller: _description,
            maxLength: StageSetLimits.maxDescriptionLength,
            minLines: 1,
            maxLines: 3,
            decoration:
                InputDecoration(labelText: l10n.stageSetFigureDescription),
            onChanged: (text) =>
                widget.onChanged((f) => f.withChanges(description: text)),
          ),
          TagEditor(
            key: const ValueKey('stageSetFigureTags'),
            tags: figure.tags,
            suggestions: widget.suggestions,
            onChanged: (tags) async {
              final changed = figure.withChanges(tags: tags);
              widget.onChanged((f) => f.withChanges(tags: tags));
              return changed.tags;
            },
          ),
        ],
      ),
    );
  }
}

/// The answer to "Stories play this stage set": overwrite (no [copyTitle]) or save the edited
/// version as a new stage set named [copyTitle].
final class _UsedChoice {
  const _UsedChoice({this.copyTitle});

  final String? copyTitle;
}
