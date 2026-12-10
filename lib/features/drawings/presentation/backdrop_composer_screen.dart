// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../domain/drawing.dart';
import '../domain/drawing_library.dart';
import '../domain/figure.dart';
import '../domain/figure_orientation.dart';
import '../domain/ids.dart';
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

/// A layout's canvas: the fill with the items placed on it (16:9, the theater's proportions,
/// ADR-0007). With [onItemTap] / [onItemTransform] the items can be edited.
class LayoutStage extends StatelessWidget {
  const LayoutStage({
    super.key,
    required this.fill,
    required this.items,
    required this.figures,
    this.selected,
    this.onItemTap,
    this.onItemTransformStart,
    this.onItemTransform,
  });

  final LayoutFill fill;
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
              GradientLayoutFill() => null,
            },
            gradient: switch (fill) {
              SolidLayoutFill() => null,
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

/// Composes a backdrop (a [SceneryLayout]) from figures of any drawing: pick figures (filter
/// chips by suggested role, background elements by default; any figure can be placed),
/// "arrange" places them, then drag, pinch, tap to flip and order them; pick a fill
/// and save. Editing an existing [layout] replaces it.
class BackdropComposerScreen extends ConsumerStatefulWidget {
  const BackdropComposerScreen({super.key, this.layout});

  final SceneryLayout? layout;

  @override
  ConsumerState<BackdropComposerScreen> createState() =>
      _BackdropComposerScreenState();
}

class _BackdropComposerScreenState
    extends ConsumerState<BackdropComposerScreen> {
  late final DrawingLibrary _library = ref.read(drawingLibraryProvider);
  late final TextEditingController _name =
      TextEditingController(text: widget.layout?.name ?? '');
  late List<LayoutItem> _items = [...?widget.layout?.items];
  late LayoutFill _fill = widget.layout?.fill ?? FillPreset.grass.fill;
  int? _selected;
  DrawingId? _filter;

  /// The suggested roles offered in the picker; any figure can be placed (ADR-0011).
  Set<SuggestedRole> _roles = {SuggestedRole.scenery};
  double _gestureStartScale = 1;
  bool _saving = false;
  ({List<Drawing> drawings, List<Figure> figures})? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final drawings = await _library.drawings();
    final figures = await _library.figures();
    if (mounted) setState(() => _data = (drawings: drawings, figures: figures));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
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
    setState(() {
      _items = autoArrange([
        for (final item in _items)
          if (figures[item.figure] case final figure?)
            (
              figure: figure,
              drawingHeightPx: heights[figure.drawing] ?? figure.box.height
            ),
      ]);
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
        (item) => LayoutItem(
              figure: item.figure,
              x: item.x,
              y: item.y,
              scale: item.scale,
              facing: item.facing == StageFacing.left
                  ? StageFacing.right
                  : StageFacing.left,
            ));
    setState(() => _selected = index);
  }

  void _transform(int index, Offset moved, double scale) {
    _update(
        index,
        (item) => LayoutItem(
              figure: item.figure,
              x: (item.x + moved.dx).clamp(0.0, 1.0),
              y: (item.y + moved.dy).clamp(0.0, 1.0),
              scale: (_gestureStartScale * scale)
                  .clamp(LayoutLimits.minScale, LayoutLimits.maxScale),
              facing: item.facing,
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
    try {
      await _library.saveLayout(
          id: widget.layout?.id, name: _name.text, fill: _fill, items: _items);
    } catch (_) {
      // An element was deleted meanwhile (the library rejects unknown figures).
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).actionFailed)));
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final data = _data;
    return Scaffold(
      appBar: AppBar(
        title:
            Text(widget.layout == null ? l10n.composerNew : l10n.composerEdit),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton.icon(
              key: const ValueKey('composerSave'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
              onPressed:
                  data == null || _saving || _items.isEmpty ? null : _save,
              icon: const Icon(Icons.check),
              label: Text(l10n.composerSave),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: data == null
            ? const Center(child: CircularProgressIndicator())
            : LayoutBuilder(builder: (context, constraints) {
                final stage = _stage();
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

  Widget _stage() => AspectRatio(
        key: const ValueKey('composerStage'),
        aspectRatio: StageFrame.aspectRatio,
        child: GestureDetector(
          onTap: () => setState(() => _selected = null),
          child: LayoutStage(
            fill: _fill,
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
      );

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
    // A column (not a lazy list): the panel is short and every element stays reachable.
    return SingleChildScrollView(
      key: const ValueKey('composerPanel'),
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final preset in FillPreset.values)
              ChoiceChip(
                key: ValueKey('fill-${preset.name}'),
                label: Text(preset.label(l10n)),
                selected: _fill == preset.fill,
                onSelected: (_) => setState(() => _fill = preset.fill),
              ),
          ]),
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
