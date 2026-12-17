// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/widgets/roomy_title.dart';
import '../domain/stage_set.dart';
import '../domain/stage_set_plates.dart';
import 'stage_set_editor_screen.dart' show startingRole;
import 'stories_providers.dart';

/// How long the plate preview waits after a change of the parts taken out before painting.
const plateChoiceDebounce = Duration(milliseconds: 500);

/// What "Next" chose: the new background [plate], the parts it paints out ([takenOut]) and
/// those parts placed as [takenOutFigures] places them.
typedef PlateChoice = ({
  Figure plate,
  Set<FigureId> takenOut,
  List<PlacedFigure> parts,
});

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

/// "Make a stage set" from an image (ADR-0015): the drawing with its cut-outs outlined and
/// numbered ([DrawingFigureChooser]); a tap takes a part out (hatched) or puts it back. A
/// preview shows the background with the taken-out parts painted out. "Next" makes the
/// background plate ([BackgroundPlates.makePlate]; the whole image when nothing is taken out,
/// the automatic plate when everything is) and pops with a [PlateChoice]: the plate and the
/// taken-out parts at their original places ([takenOutFigures]). Back pops null. It only
/// chooses (plan add-scene-dialog): [makeStageSetFromImages] turns choices into a new stage set,
/// the editor's "Change what stays" and "Add scene" into a scene.
///
/// With [current] (a plate's recipe, from "Change what stays") it starts with that recipe's
/// parts taken out; otherwise with [preselected] (a draft from the AI scan: the movable figures
/// and actors, plan stage-set-drafts), with a hint saying so. [progress] ("Image 2 of 3") is
/// shown under the title.
class StageSetFromImageScreen extends ConsumerStatefulWidget {
  const StageSetFromImageScreen(
      {super.key,
      required this.drawing,
      this.current,
      this.preselected,
      this.progress});

  final DrawingId drawing;
  final PlateRecipe? current;

  /// The cut-outs taken out at first when there is no [current] recipe.
  final Set<FigureId>? preselected;
  final String? progress;

  @override
  ConsumerState<StageSetFromImageScreen> createState() =>
      _StageSetFromImageScreenState();
}

typedef _Data = ({Drawing drawing, List<Figure> cutOuts});

class _StageSetFromImageScreenState
    extends ConsumerState<StageSetFromImageScreen> {
  late final DrawingLibrary _library = ref.read(drawingLibraryProvider);
  late final BackgroundPlates _plates = ref.read(backgroundPlatesProvider);
  late final PlateTidier _tidier = ref.read(plateTidierProvider);
  _Data? _data;
  var _missing = false;
  var _failed = false;
  Set<FigureId> _takenOut = const {};
  Uint8List? _preview;
  var _painting = false;
  var _making = false;
  Timer? _debounce;
  // Only the newest preview is shown.
  var _generation = 0;

  @override
  void initState() {
    super.initState();
    // Needed if the screen is left while a plate is made.
    _tidier;
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final Drawing drawing;
    final List<Figure> cutOuts;
    final Uint8List? image;
    try {
      final found = await _library.drawing(widget.drawing);
      if (found == null) {
        if (mounted) setState(() => _missing = true);
        return;
      }
      drawing = found;
      cutOuts = await _library.figures(drawing: drawing.id);
      image = await _library.drawingBytes(drawing.id);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
      return;
    }
    if (!mounted) return;
    final ids = {for (final f in cutOuts) f.id};
    setState(() {
      _data = (drawing: drawing, cutOuts: cutOuts);
      _preview = image;
      _takenOut = switch (widget.current) {
        AllCutOutsRemoved() => ids,
        ChosenRemoved(:final removed) => removed.intersection(ids),
        null => widget.preselected?.intersection(ids) ?? const {},
      };
    });
    if (_takenOut.isNotEmpty) _schedulePreview();
  }

  void _choose(Set<FigureId> takenOut) {
    setState(() => _takenOut = takenOut);
    _schedulePreview();
  }

  void _toggle(FigureId id) => _choose(_takenOut.contains(id)
      ? ({..._takenOut}..remove(id))
      : {..._takenOut, id});

  void _schedulePreview() {
    final generation = ++_generation;
    _debounce?.cancel();
    setState(() => _painting = true);
    _debounce = Timer(plateChoiceDebounce, () => _paint(generation));
  }

  Future<void> _paint(int generation) async {
    final takenOut = _takenOut;
    Uint8List? bytes;
    try {
      bytes = await _plates.preview(widget.drawing, takenOut);
    } catch (_) {
      bytes = null;
    }
    if (!mounted || generation != _generation) return;
    setState(() {
      if (bytes != null) _preview = bytes;
      _painting = false;
    });
  }

  bool get _canGoOn {
    final data = _data;
    // Nothing taken out keeps the whole image as the background (owner, 2026-12-14); a drawing
    // without cut-outs becomes its automatic plate, which is the whole image too.
    return data != null && !_making;
  }

  Future<void> _next() async {
    final data = _data!;
    final takenOut = _takenOut;
    setState(() => _making = true);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    Figure? plate;
    try {
      plate = await _plates.makePlate(data.drawing.id, takenOut);
    } catch (_) {
      plate = null;
    }
    if (!mounted) {
      // Left while the plate was made: nothing will use it.
      if (plate?.plate is ChosenRemoved) {
        await _tidier.deleteUnused([plate!.id.value]);
      }
      return;
    }
    if (plate == null) {
      setState(() => _making = false);
      messenger.showSnackBar(SnackBar(content: Text(l10n.actionFailed)));
      return;
    }
    // Only the parts painted out stand on the stage (a part without a mask stays in the image).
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
    if (!mounted) return;
    final parts = takenOutFigures(data.drawing, data.cutOuts, painted);
    navigator.pop<PlateChoice>((plate: plate, takenOut: painted, parts: parts));
  }

  Future<bool> _hasMask(FigureId id) async {
    try {
      return await _library.maskBytes(id) != null;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final data = _data;
    final progress = widget.progress;
    final bar = roomyTitle(context, Text(l10n.stageSetFromImageTitle),
        subtitle: progress == null
            ? null
            : Text(progress, key: const ValueKey('fromImageProgress')));
    return Scaffold(
      appBar: AppBar(
        title: bar.title,
        bottom: bar.bottom,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton.icon(
              key: const ValueKey('fromImageNext'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
              onPressed: _canGoOn ? _next : null,
              icon: _making
                  ? const SizedBox.square(
                      key: ValueKey('fromImageMaking'),
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.arrow_forward),
              label: Text(l10n.fromImageNext),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: _missing || _failed
            ? Center(
                child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                    _missing ? l10n.fromImageMissing : l10n.actionFailed,
                    key: const ValueKey('fromImageMissing'),
                    textAlign: TextAlign.center),
              ))
            : data == null
                ? const Center(child: CircularProgressIndicator())
                : LayoutBuilder(builder: (context, constraints) {
                    final chooser = Padding(
                      padding: const EdgeInsets.all(12),
                      child: DrawingFigureChooser(
                        drawing: data.drawing,
                        figures: data.cutOuts,
                        marked: _takenOut,
                        onToggle: _toggle,
                      ),
                    );
                    final sideBySide = constraints.maxWidth >= 840 ||
                        constraints.maxWidth > constraints.maxHeight;
                    if (sideBySide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(flex: 3, child: chooser),
                          Expanded(
                            flex: 2,
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _previewBox(context),
                                  const SizedBox(height: 12),
                                  _controls(context, data),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    }
                    // With large text the preview and controls scroll in at most 55 % of
                    // the height rather than overflow; the drawing keeps the rest.
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: chooser),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                              maxHeight: constraints.maxHeight * 0.55),
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12),
                                  child: _previewBox(context, height: 160),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: _controls(context, data),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  }),
      ),
    );
  }

  /// The background as it will be: the drawing with the taken-out parts painted out.
  Widget _previewBox(BuildContext context, {double? height}) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final bytes = _preview;
    final image = DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Stack(fit: StackFit.expand, children: [
        if (bytes != null)
          Padding(
            padding: const EdgeInsets.all(6),
            child: Image.memory(bytes,
                key: const ValueKey('fromImagePreview'),
                fit: BoxFit.contain,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) => const SizedBox.expand()),
          ),
        if (_painting)
          const Center(
              child: CircularProgressIndicator(
                  key: ValueKey('fromImagePainting'))),
      ]),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l10n.fromImagePreview,
            style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 4),
        height == null
            ? AspectRatio(aspectRatio: StageFrame.aspectRatio, child: image)
            : SizedBox(height: height, child: image),
      ],
    );
  }

  Widget _controls(BuildContext context, _Data data) {
    final l10n = AppLocalizations.of(context);
    final all = {for (final f in data.cutOuts) f.id};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          data.cutOuts.isEmpty ? l10n.fromImageNoParts : l10n.fromImageHint,
          key: const ValueKey('fromImageHint'),
        ),
        if (widget.current == null &&
            (widget.preselected?.isNotEmpty ?? false) &&
            data.cutOuts.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(children: [
            const Icon(Icons.auto_awesome),
            const SizedBox(width: 8),
            Expanded(
                child: Text(l10n.fromImageAiChose,
                    key: const ValueKey('fromImageAiChose'))),
          ]),
        ],
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(
            key: const ValueKey('fromImageTakeAll'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
            onPressed: data.cutOuts.isEmpty || _takenOut.length == all.length
                ? null
                : () => _choose(all),
            icon: const Icon(Icons.select_all),
            label: Text(l10n.fromImageTakeAll),
          ),
          OutlinedButton.icon(
            key: const ValueKey('fromImageKeepAll'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
            onPressed: _takenOut.isEmpty ? null : () => _choose(const {}),
            icon: const Icon(Icons.deselect),
            label: Text(l10n.fromImageKeepAll),
          ),
        ]),
      ],
    );
  }
}
