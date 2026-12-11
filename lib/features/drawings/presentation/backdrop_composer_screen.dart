// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../domain/drawing.dart';
import '../domain/drawing_library.dart';
import '../domain/figure.dart';
import '../domain/figure_orientation.dart';
import '../domain/ids.dart';
import '../domain/flat_images.dart';
import '../domain/saved_backdrop.dart';
import '../domain/scenery_layout.dart';
import '../domain/stage_layout.dart';
import 'drawing_thumbnail.dart';
import 'drawings_providers.dart';
import 'figure_sprite.dart';
import 'role_tiles.dart';

/// The fill presets of the composer.
enum FillPreset {
  paper(SolidLayoutFill(0xFFFFF8E7)),
  sky(GradientLayoutFill(topArgb: 0xFF7EC8F2, bottomArgb: 0xFFE8F6FF)),
  night(GradientLayoutFill(topArgb: 0xFF0E1A3A, bottomArgb: 0xFF2E3F72)),
  grass(GradientLayoutFill(topArgb: 0xFFBFE6FF, bottomArgb: 0xFF7DBE5A)),
  sand(GradientLayoutFill(topArgb: 0xFFBFE6FF, bottomArgb: 0xFFE9CF8E));

  const FillPreset(this.fill);

  final LayoutFill fill;

  String label(AppLocalizations l10n) => switch (this) {
        paper => l10n.fillPaper,
        sky => l10n.fillSky,
        night => l10n.fillNight,
        grass => l10n.fillGrass,
        sand => l10n.fillSand,
      };
}

/// A backdrop's canvas: the fill (or a [base] layer) with the items placed on it (16:9, the
/// theater's proportions, ADR-0007). With [onItemTap] / [onItemTransform] the items can be edited.
class LayoutStage extends StatelessWidget {
  const LayoutStage({
    super.key,
    required this.fill,
    this.base,
    required this.items,
    required this.figures,
    this.selected,
    this.onItemTap,
    this.onItemTransformStart,
    this.onItemTransform,
  });

  /// Null: no fill (the [base] layer shows).
  final LayoutFill? fill;

  /// Painted under the items (a drawing base).
  final Widget? base;
  final List<LayoutItem> items;
  final Map<FigureId, Figure> figures;
  final int? selected;
  final void Function(int index)? onItemTap;
  final void Function(int index)? onItemTransformStart;

  /// [moved] is in stage shares (0..1), [scale] relative to the gesture's start.
  final void Function(int index, Offset moved, double scale)? onItemTransform;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.maxWidth, h = constraints.maxHeight;
      return ClipRect(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: switch (fill) {
              SolidLayoutFill(:final argb) => Color(argb),
              GradientLayoutFill() || null => null,
            },
            gradient: switch (fill) {
              SolidLayoutFill() || null => null,
              GradientLayoutFill(:final topArgb, :final bottomArgb) =>
                LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(topArgb), Color(bottomArgb)]),
            },
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (base case final base?) Positioned.fill(child: base),
              for (var i = 0; i < items.length; i++)
                if (figures[items[i].figure] case final figure?)
                  _placed(i, items[i], figure, w, h),
            ],
          ),
        ),
      );
    });
  }

  Widget _placed(
      int index, LayoutItem item, Figure figure, double w, double h) {
    final height = h * StageFrame.figureHeightShare * item.scale;
    final width = height * figure.box.width / figure.box.height;
    final pose = displayPose(figure.orientation, item.facing);
    Widget art = DecoratedBox(
      decoration: BoxDecoration(
        border: selected == index
            ? Border.all(color: const Color(0xFFFFB300), width: 3)
            : null,
      ),
      child: FigureSprite(
          figure: figure.id,
          pose: (mirrored: pose.mirrored, rotationDeg: 0),
          fit: BoxFit.fill),
    );
    // A figure drawn from above turns about its centre (as on stage); the touch area is its
    // turned bounds, so every visible part can be tapped and dragged, and drags stay unturned.
    var boxWidth = width, boxHeight = height;
    if (pose.rotationDeg != 0) {
      final angle = pose.rotationDeg * math.pi / 180;
      final cos = math.cos(angle).abs(), sin = math.sin(angle).abs();
      boxWidth = width * cos + height * sin;
      boxHeight = width * sin + height * cos;
      art = OverflowBox(
        minWidth: width,
        maxWidth: width,
        minHeight: height,
        maxHeight: height,
        child: Transform.rotate(angle: -angle, child: art),
      );
    }
    return Positioned(
      key: ValueKey('composerItem-$index'),
      left: item.x * w - boxWidth / 2,
      top: item.y * h - height / 2 - boxHeight / 2,
      width: boxWidth,
      height: boxHeight,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onItemTap == null ? null : () => onItemTap!(index),
        onScaleStart: onItemTransform == null
            ? null
            : (_) => onItemTransformStart?.call(index),
        onScaleUpdate: onItemTransform == null
            ? null
            : (details) => onItemTransform!(
                index,
                Offset(details.focalPointDelta.dx / w,
                    details.focalPointDelta.dy / h),
                details.scale),
        child: art,
      ),
    );
  }
}

/// The backdrop editor (ADR-0013): a saved backdrop's recipe. The base is empty paper with a
/// fill, or a drawing whose figures are outlined (tap: keep ↔ paint out; the preview shows the
/// painted-out drawing). Figures of any drawing are added as items (filter chips by suggested
/// role, background elements by default; any figure can be placed); "arrange" places them, then
/// drag, pinch, tap to flip and order them. Saving stores the recipe and renders its flat image.
///
/// [backdrop]: edit it (or, with [copy], start a new backdrop from its recipe). Otherwise a new
/// backdrop on [base] (default: paper).
class BackdropComposerScreen extends ConsumerStatefulWidget {
  const BackdropComposerScreen(
      {super.key, this.backdrop, this.copy = false, this.base});

  final SavedBackdrop? backdrop;
  final bool copy;
  final BackdropBase? base;

  @override
  ConsumerState<BackdropComposerScreen> createState() =>
      _BackdropComposerScreenState();
}

/// How long the preview waits after a keep/remove change before painting out (ms).
const basePreviewDebounce = Duration(milliseconds: 500);

class _BackdropComposerScreenState
    extends ConsumerState<BackdropComposerScreen> {
  late final DrawingLibrary _library = ref.read(drawingLibraryProvider);
  late final TextEditingController _name =
      TextEditingController(text: widget.backdrop?.name ?? '');
  late List<LayoutItem> _items = [
    for (final item in widget.backdrop?.items ?? const <LayoutItem>[])
      widget.copy ? item.copied() : item,
  ];
  late BackdropBase _base =
      widget.backdrop?.base ?? widget.base ?? PaperBase(FillPreset.grass.fill);
  int? _selected;
  DrawingId? _filter;

  /// The suggested roles offered in the picker; any figure can be placed (ADR-0011).
  Set<SuggestedRole> _roles = {SuggestedRole.scenery};
  double _gestureStartScale = 1;
  bool _saving = false;
  ({List<Drawing> drawings, List<Figure> figures})? _data;

  /// The drawing base's image as shown: the drawing, then its painted-out preview.
  Uint8List? _baseImage;
  bool _painting = false;
  Timer? _debounce;
  int _paintRun = 0;

  bool get _editing => widget.backdrop != null && !widget.copy;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final drawings = await _library.drawings();
    final figures = await _library.figures();
    if (!mounted) return;
    setState(() => _data = (drawings: drawings, figures: figures));
    if (_base case final DrawingBase base) {
      final bytes = await _library.drawingBytes(base.drawing);
      if (!mounted) return;
      setState(() => _baseImage ??= bytes);
      await _paint();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _name.dispose();
    super.dispose();
  }

  /// Paints the removed figures out of the base drawing for the preview.
  Future<void> _paint() async {
    final base = _base;
    if (base is! DrawingBase) return;
    final run = ++_paintRun;
    setState(() => _painting = true);
    Uint8List? painted;
    try {
      painted = await ref.read(backdropFlatsProvider).paintedBase(base);
    } catch (_) {
      painted = null;
    }
    if (!mounted || run != _paintRun) return;
    setState(() {
      _painting = false;
      if (painted != null) _baseImage = painted;
    });
  }

  void _toggleBaseFigure(Figure figure) {
    final base = _base;
    if (base is! DrawingBase) return;
    final next = base.choiceFor(figure) == BaseFigureChoice.keep
        ? BaseFigureChoice.remove
        : BaseFigureChoice.keep;
    setState(() {
      _base = DrawingBase(base.drawing, {...base.choices, figure.id: next});
      _painting = true;
    });
    // A paint still running shows the old choices: its result is dropped.
    _paintRun++;
    _debounce?.cancel();
    _debounce = Timer(basePreviewDebounce, _paint);
  }

  Map<FigureId, Figure> get _figures =>
      {for (final f in _data?.figures ?? const <Figure>[]) f.id: f};

  bool _chosen(FigureId id) => _items.any((item) => item.figure == id);

  void _toggle(Figure figure) {
    setState(() {
      if (_chosen(figure.id)) {
        _items = [
          for (final item in _items)
            if (item.figure != figure.id) item
        ];
        _selected = null;
      } else if (_items.length < LayoutLimits.maxItems) {
        _items = [
          ..._items,
          LayoutItem(
              figure: figure.id,
              x: 0.5,
              y: arrangeGroundLine,
              facing: figure.orientation.drawnLook),
        ];
        _selected = _items.length - 1;
      }
    });
  }

  void _arrange() {
    final data = _data;
    if (data == null) return;
    final heights = {for (final d in data.drawings) d.id: d.heightPx};
    final figures = _figures;
    final arranged = autoArrange([
      for (final item in _items)
        if (figures[item.figure] case final figure?)
          (
            figure: figure,
            drawingHeightPx: heights[figure.drawing] ?? figure.box.height
          ),
    ]);
    // Each placement goes back onto an item of its figure, so item ids stay (ADR-0013).
    final unused = [..._items];
    setState(() {
      _items = [
        for (final placed in arranged)
          if (unused.indexWhere((i) => i.figure == placed.figure) case final at
              when at >= 0)
            unused.removeAt(at).withChanges(
                x: placed.x,
                y: placed.y,
                scale: placed.scale,
                facing: placed.facing)
          else
            placed,
      ];
      _selected = null;
    });
  }

  void _update(int index, LayoutItem Function(LayoutItem item) change) {
    setState(() => _items = [
          for (var i = 0; i < _items.length; i++)
            i == index ? change(_items[i]) : _items[i]
        ]);
  }

  void _flip(int index) {
    _update(
        index,
        (item) => item.withChanges(
            facing: item.facing == StageFacing.left
                ? StageFacing.right
                : StageFacing.left));
    setState(() => _selected = index);
  }

  void _transform(int index, Offset moved, double scale) {
    _update(
        index,
        (item) => item.withChanges(
              x: (item.x + moved.dx).clamp(0.0, 1.0),
              y: (item.y + moved.dy).clamp(0.0, 1.0),
              scale: (_gestureStartScale * scale)
                  .clamp(LayoutLimits.minScale, LayoutLimits.maxScale),
            ));
  }

  void _reorder({required bool toFront}) {
    final index = _selected;
    if (index == null) return;
    final item = _items[index];
    setState(() {
      _items = [..._items]..removeAt(index);
      if (toFront) {
        _items.add(item);
        _selected = _items.length - 1;
      } else {
        _items.insert(0, item);
        _selected = 0;
      }
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final SavedBackdrop saved;
    try {
      saved = await _library.saveBackdrop(
          id: _editing ? widget.backdrop!.id : null,
          name: _name.text,
          base: _base,
          items: _items);
    } catch (_) {
      // A figure or the base drawing was deleted meanwhile (the library rejects it).
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text(l10n.actionFailed)));
      return;
    }
    try {
      await ref.read(backdropFlatsProvider).flatImage(saved.id);
    } catch (_) {
      // The recipe is saved; its flat image is rendered again on first use.
      messenger.showSnackBar(SnackBar(content: Text(l10n.actionFailed)));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final data = _data;
    final hasBase = _base is DrawingBase;
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? l10n.composerEdit : l10n.composerNew),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton.icon(
              key: const ValueKey('composerSave'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
              onPressed: data == null || _saving || (_items.isEmpty && !hasBase)
                  ? null
                  : _save,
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
                final stage = _stage(data);
                final panel = _panel(context, data);
                if (constraints.maxWidth > constraints.maxHeight) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                          flex: 3,
                          child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Center(child: stage))),
                      Expanded(flex: 2, child: panel),
                    ],
                  );
                }
                return Column(children: [
                  Padding(padding: const EdgeInsets.all(12), child: stage),
                  Expanded(child: panel),
                ]);
              }),
      ),
    );
  }

  Widget _stage(({List<Drawing> drawings, List<Figure> figures}) data) {
    final base = _base;
    Drawing? drawing;
    if (base case DrawingBase(drawing: final id)) {
      for (final d in data.drawings) {
        if (d.id == id) drawing = d;
      }
    }
    return AspectRatio(
      key: const ValueKey('composerStage'),
      aspectRatio: StageFrame.aspectRatio,
      child: GestureDetector(
        onTap: () => setState(() => _selected = null),
        child: Stack(children: [
          Positioned.fill(
            child: LayoutStage(
              fill: switch (base) {
                PaperBase(:final fill) => fill,
                DrawingBase() => const SolidLayoutFill(paperArgbColour),
              },
              base: base is DrawingBase && drawing != null
                  ? _DrawingBaseLayer(
                      drawing: drawing,
                      image: _baseImage,
                      figures: [
                        for (final f in data.figures)
                          if (f.drawing == drawing.id) f
                      ],
                      base: base,
                      onToggle: _toggleBaseFigure,
                    )
                  : null,
              items: _items,
              figures: _figures,
              selected: _selected,
              onItemTap: _flip,
              onItemTransformStart: (index) {
                _gestureStartScale = _items[index].scale;
                setState(() => _selected = index);
              },
              onItemTransform: _transform,
            ),
          ),
          if (_painting)
            const Positioned(
              right: 8,
              top: 8,
              child: SizedBox.square(
                  key: ValueKey('composerPainting'),
                  dimension: 28,
                  child: CircularProgressIndicator(strokeWidth: 3)),
            ),
        ]),
      ),
    );
  }

  Widget _panel(BuildContext context,
      ({List<Drawing> drawings, List<Figure> figures}) data) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final scanned = [
      for (final d in data.drawings)
        if (d.origin is Scanned) d
    ];
    final offered = [
      for (final f in data.figures)
        if (_roles.contains(f.role) &&
            (_filter == null || f.drawing == _filter))
          f
    ];
    final selected = _selected;
    final base = _base;
    // A column (not a lazy list): the panel is short and every element stays reachable.
    return SingleChildScrollView(
      key: const ValueKey('composerPanel'),
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (base is DrawingBase) ...[
            Text(l10n.composerBaseHint,
                key: const ValueKey('composerBaseHint'),
                style: textTheme.bodyMedium),
            const SizedBox(height: 4),
          ],
          Text(l10n.composerHint, style: textTheme.bodyMedium),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.tonalIcon(
              key: const ValueKey('composerArrange'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
              onPressed: _items.isEmpty ? null : _arrange,
              icon: const Icon(Icons.auto_awesome),
              label: Text(l10n.composerArrange),
            ),
            OutlinedButton.icon(
              key: const ValueKey('composerFront'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
              onPressed:
                  selected == null ? null : () => _reorder(toFront: true),
              icon: const Icon(Icons.flip_to_front),
              label: Text(l10n.composerFront),
            ),
            OutlinedButton.icon(
              key: const ValueKey('composerBack'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
              onPressed:
                  selected == null ? null : () => _reorder(toFront: false),
              icon: const Icon(Icons.flip_to_back),
              label: Text(l10n.composerBack),
            ),
            OutlinedButton.icon(
              key: const ValueKey('composerRemove'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
              onPressed: selected == null
                  ? null
                  : () {
                      final figure = _figures[_items[selected].figure];
                      if (figure != null) _toggle(figure);
                    },
              icon: const Icon(Icons.remove_circle_outline),
              label: Text(l10n.composerRemove),
            ),
          ]),
          if (base is PaperBase) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final preset in FillPreset.values)
                ChoiceChip(
                  key: ValueKey('fill-${preset.name}'),
                  label: Text(preset.label(l10n)),
                  selected: base.fill == preset.fill,
                  onSelected: (_) =>
                      setState(() => _base = PaperBase(preset.fill)),
                ),
            ]),
          ],
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('composerName'),
            controller: _name,
            maxLength: FigureLimits.maxNameLength,
            decoration: InputDecoration(labelText: l10n.composerName),
          ),
          Text(l10n.composerElements, style: textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            ChoiceChip(
              key: const ValueKey('composerFilter-all'),
              label: Text(l10n.composerAllDrawings),
              selected: _filter == null,
              onSelected: (_) => setState(() => _filter = null),
            ),
            for (final drawing in scanned)
              ChoiceChip(
                key: ValueKey('composerFilter-${drawing.id.value}'),
                avatar: SizedBox.square(
                    dimension: 32, child: DrawingThumbnail(drawing: drawing)),
                label: Text('${scanned.indexOf(drawing) + 1}'),
                selected: _filter == drawing.id,
                onSelected: (_) => setState(() => _filter = drawing.id),
              ),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (role, label) in [
              (SuggestedRole.scenery, l10n.composerRoleScenery),
              (SuggestedRole.prop, l10n.composerRoleProp),
              (SuggestedRole.actor, l10n.composerRoleActor),
            ])
              FilterChip(
                key: ValueKey('composerRole-${role.name}'),
                avatar: Icon(roleIcon(role)),
                label: Text(label),
                selected: _roles.contains(role),
                onSelected: (on) => setState(() => _roles =
                    on ? {..._roles, role} : ({..._roles}..remove(role))),
              ),
          ]),
          const SizedBox(height: 8),
          if (offered.isEmpty)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(l10n.composerNoElements,
                  key: const ValueKey('composerNoElements')),
            )
          else
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final figure in offered)
                _ElementTile(
                  key: ValueKey('composerElement-${figure.id.value}'),
                  figure: figure,
                  chosen: _chosen(figure.id),
                  onTap: () => _toggle(figure),
                ),
            ]),
        ],
      ),
    );
  }
}

/// A drawing base on the stage: the (painted-out) drawing contained and centred, each of its
/// figures outlined; tap toggles keep ↔ remove (a removed one is hatched).
class _DrawingBaseLayer extends StatelessWidget {
  const _DrawingBaseLayer({
    required this.drawing,
    required this.image,
    required this.figures,
    required this.base,
    required this.onToggle,
  });

  final Drawing drawing;
  final Uint8List? image;
  final List<Figure> figures;
  final DrawingBase base;
  final void Function(Figure figure) onToggle;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.maxWidth, h = constraints.maxHeight;
      final fit = math.min(w / drawing.widthPx, h / drawing.heightPx);
      final left = (w - drawing.widthPx * fit) / 2;
      final top = (h - drawing.heightPx * fit) / 2;
      final bytes = image;
      return Stack(children: [
        Positioned(
          left: left,
          top: top,
          width: drawing.widthPx * fit,
          height: drawing.heightPx * fit,
          child: bytes == null
              ? const SizedBox.shrink()
              : Image.memory(bytes,
                  key: const ValueKey('composerBaseImage'),
                  fit: BoxFit.fill,
                  gaplessPlayback: true,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink()),
        ),
        // Larger boxes first, so a small figure on a big one stays tappable.
        for (final figure in [...figures]..sort((a, b) =>
            (b.box.width * b.box.height).compareTo(a.box.width * a.box.height)))
          Positioned(
            key: ValueKey('baseFigure-${figure.id.value}'),
            left: left + figure.box.x * fit,
            top: top + figure.box.y * fit,
            width: math.max(24, figure.box.width * fit),
            height: math.max(24, figure.box.height * fit),
            child: Semantics(
              button: true,
              selected: base.choiceFor(figure) == BaseFigureChoice.keep,
              label: figure.name,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onToggle(figure),
                child: CustomPaint(
                  painter: _OutlinePainter(
                      removed:
                          base.choiceFor(figure) == BaseFigureChoice.remove),
                ),
              ),
            ),
          ),
      ]);
    });
  }
}

/// A kept figure's outline (solid) or a removed one's (dashed red with hatching).
class _OutlinePainter extends CustomPainter {
  const _OutlinePainter({required this.removed});

  final bool removed;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(6));
    if (!removed) {
      canvas.drawRRect(
          rrect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = const Color(0xCC2E7D32));
      return;
    }
    canvas.save();
    canvas.clipRRect(rrect);
    canvas.drawRect(rect, Paint()..color = const Color(0x33FFFFFF));
    final hatch = Paint()
      ..strokeWidth = 2
      ..color = const Color(0x99C62828);
    for (var d = -size.height; d < size.width; d += 12) {
      canvas.drawLine(
          Offset(d, size.height), Offset(d + size.height, 0), hatch);
    }
    canvas.restore();
    canvas.drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFFC62828));
  }

  @override
  bool shouldRepaint(_OutlinePainter old) => old.removed != removed;
}

class _ElementTile extends StatelessWidget {
  const _ElementTile({
    super.key,
    required this.figure,
    required this.chosen,
    required this.onTap,
  });

  final Figure figure;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      selected: chosen,
      label: figure.name,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 88,
          height: 88,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: chosen ? colors.primaryContainer : colors.surfaceContainer,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: chosen ? colors.primary : colors.outlineVariant,
                width: chosen ? 3 : 1),
          ),
          child: Stack(children: [
            Positioned.fill(child: FigureSprite(figure: figure.id)),
            if (chosen)
              Align(
                  alignment: Alignment.topRight,
                  child: Icon(Icons.check_circle, color: colors.primary)),
          ]),
        ),
      ),
    );
  }
}
