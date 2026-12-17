// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/widgets/roomy_title.dart';
import '../../../core/widgets/leave_dialog.dart';
import '../data/stage_set_codec.dart';
import '../domain/stage_set.dart';
import '../domain/stage_set_library.dart';
import '../domain/stage_set_plates.dart';
import '../domain/stage_set_show.dart';
import '../domain/start_size.dart';
import 'add_scene_dialog.dart';
import 'background_figures.dart';
import 'stage_set_canvas.dart';
import 'stage_set_from_image_screen.dart';
import 'stage_set_path.dart';
import 'stage_set_play.dart';
import 'stories_providers.dart';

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
/// Decision 3): from its size class ([startScale]); 1 without one or when its description can't
/// be read.
Future<double> startScaleOf(DrawingLibrary library, Figure figure,
    {required bool live}) async {
  if (figure.plate != null) return 1;
  SizeClass? size;
  try {
    size = (await library.figureMetadata(figure.id))?.description?.sizeClass;
  } on Object {
    size = null;
  }
  return startScale(
      switch (size) {
        SizeClass.tiny => StartSize.tiny,
        SizeClass.small => StartSize.small,
        SizeClass.medium => StartSize.medium,
        SizeClass.large => StartSize.large,
        SizeClass.huge => StartSize.huge,
        null => null,
      },
      baseHeightShare: StageFrame.figureHeightShare,
      live: live);
}

/// The stage set editor (ADR-0015): a row of up to six screens on a path ([StageSetPath]: add
/// a screen to the left or right, move it earlier or later, delete it; each way in may pass a
/// repeating tile, [showWaySheet]), each with a base (a paper fill or a background plate) and
/// placed figures (drag, pinch, tap to flip, to front or back, remove). The selected figure
/// gets a role (fixed, movable, actor), "speaks / makes sounds", a name, a description and
/// tags; the stage set a title and a setting. "Play through" plays the draft in the theater
/// ([playStageSet]). Saving stores it and paints its flat images.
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
  const StageSetEditorScreen({super.key, this.stageSet, this.copy = false})
      : fromImage = false,
        madePlates = const {};

  /// A new, unsaved stage set made from images ([makeStageSetFromImages]): [draft] with its
  /// plate bases; [madePlates] are those plates that were made for it (deleted if left unsaved).
  const StageSetEditorScreen.fromImage(
      {super.key, required StageSet draft, this.madePlates = const {}})
      : stageSet = draft,
        copy = false,
        fromImage = true;

  final StageSet? stageSet;
  final bool copy;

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
});

class _StageSetEditorScreenState extends ConsumerState<StageSetEditorScreen> {
  late final DrawingLibrary _library = ref.read(drawingLibraryProvider);
  late final StageSetLibrary _stageSets = ref.read(stageSetLibraryProvider);
  late final PlateTidier _tidier = ref.read(plateTidierProvider);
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
  late final String _initialScreens = encodeScreens(_screens);
  late final String _initialTitle = _title.text;
  late final String _initialSetting = _setting.text;
  bool _textChanged = false;

  /// Leaving now would lose something: a draft from an image (its parts were chosen already),
  /// or any change to the title, the setting or the screens.
  bool get _changed =>
      !_saved &&
      (widget.fromImage ||
          _textChanged ||
          encodeScreens(_screens) != _initialScreens);

  void _onText() {
    final changed =
        _title.text != _initialTitle || _setting.text != _initialSetting;
    if (changed != _textChanged) setState(() => _textChanged = changed);
  }

  @override
  void initState() {
    super.initState();
    // Needed after the editor is gone (plates are tidied up on leaving).
    _library;
    _stageSets;
    _tidier;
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
    final data = (
      drawings: await _library.drawings(),
      figures: await _library.figures(withPlates: true),
      tags: await _library.allTags(),
    );
    if (!mounted) return;
    setState(() => _data = data);
  }

  @override
  void dispose() {
    // A save in flight tidies up itself when it ends.
    if (!_saved && !_saving && _made.isNotEmpty) {
      unawaited(_tidier.deleteUnused(_ids(_made)));
    }
    _title.dispose();
    _setting.dispose();
    _panelScroll.dispose();
    super.dispose();
  }

  /// The side panel's scroll; a new figure's settings sit at its top (usability review U11).
  final _panelScroll = ScrollController();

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
    final screens = [
      for (final screen in _screens)
        screen.withChanges(figures: [
          for (final f in screen.figures)
            if (figures.containsKey(FigureId(f.figure.id))) f
        ]),
    ];
    final StageSet saved;
    try {
      final id = _source?.id ?? StageSetId(newStageSetId());
      // Tags are edited outside the editor (the tab's sheet) and saved at once: keep the stored
      // ones.
      final stored = await _stageSets.stageSet(id);
      saved = await _stageSets.save(StageSet(
        id: id,
        title: _title.text,
        setting: _setting.text,
        screens: screens,
        tags: stored?.tags ?? _source?.tags ?? const [],
        createdAt: _source?.createdAt ?? now,
        updatedAt: now,
      ));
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.stageSetDeleteScreenQuestion),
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
      await playStageSet(context, ref, _draft(),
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
                icon: _saving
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
                  // Tablet or landscape: the path under the canvas, the panel beside them.
                  if (constraints.maxWidth > constraints.maxHeight) {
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
                  // Phone portrait: the path scrolls sideways above the panel.
                  return Column(children: [
                    Padding(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                        child: canvas),
                    Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: path),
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
          TextField(
            key: const ValueKey('stageSetTitle'),
            controller: _title,
            maxLength: typedStageTextLimit(
                StageSetLimits.maxTypedNameLength, _initialTitle),
            decoration: InputDecoration(labelText: l10n.stageSetTitle),
          ),
          TextField(
            key: const ValueKey('stageSetSetting'),
            controller: _setting,
            maxLength: typedStageTextLimit(
                StageSetLimits.maxTypedSettingLength, _initialSetting),
            minLines: 1,
            maxLines: 4,
            decoration: InputDecoration(labelText: l10n.stageSetSetting),
          ),
        ],
      ),
    );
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
    final scanned = scannedDrawings(data.drawings);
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
          for (final drawing in scanned)
            ChoiceChip(
              key: ValueKey('stageSetFilter-${drawing.id.value}'),
              avatar: SizedBox.square(
                  dimension: 32, child: DrawingThumbnail(drawing: drawing)),
              label: Text(drawingLabels[drawing.id]!),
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
