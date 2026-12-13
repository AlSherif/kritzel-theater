// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../domain/stage_set.dart';
import 'stage_set_canvas.dart';
import 'stage_set_editor_screen.dart' show PaperPreset;

/// The icon and label of a way's direction (all four, so M4 only widens
/// [StageSetLimits.wayDirections]).
(IconData, String) wayLook(ScreenDirection direction, AppLocalizations l10n) =>
    switch (direction) {
      ScreenDirection.left => (Icons.arrow_back, l10n.stageSetWayLeft),
      ScreenDirection.right => (Icons.arrow_forward, l10n.stageSetWayRight),
      ScreenDirection.up => (Icons.arrow_upward, l10n.stageSetWayUp),
      ScreenDirection.down => (Icons.arrow_downward, l10n.stageSetWayDown),
    };

/// The row of a stage set's screens in path order (ADR-0015): a thumbnail per screen (the
/// [current] one highlighted; tap to edit it) with an arrow between each pair showing the way's
/// direction (a loop mark when it passes a repeating tile; tap to edit the way), then "Add
/// screen" ([onAdd] null: the row is full), which asks for the way's direction. Scrolls
/// sideways.
class StageSetPath extends StatelessWidget {
  const StageSetPath({
    super.key,
    required this.screens,
    required this.current,
    required this.figures,
    required this.onSelect,
    required this.onWay,
    this.onAdd,
  });

  final List<StageScreen> screens;
  final int current;
  final Map<FigureId, Figure> figures;
  final void Function(int index) onSelect;

  /// Edit the way into the screen at the index (1..).
  final void Function(int index) onWay;
  final void Function(ScreenDirection toward)? onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: 84,
      child: SingleChildScrollView(
        key: const ValueKey('stageSetPathScroll'),
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final (i, screen) in screens.indexed) ...[
            if (screen.way case final way?)
              _WayArrow(
                key: ValueKey('stageSetWay-$i'),
                way: way,
                onTap: () => onWay(i),
              ),
            Semantics(
              selected: i == current,
              button: true,
              label: l10n.stageSetScreenLabel(i + 1),
              child: InkWell(
                key: ValueKey('stageSetScreen-$i'),
                onTap: () => onSelect(i),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 128,
                  height: 80,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: i == current ? colors.primaryContainer : null,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: i == current
                            ? colors.primary
                            : colors.outlineVariant,
                        width: i == current ? 4 : 1),
                  ),
                  child: Stack(children: [
                    Positioned.fill(
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: StageFrame.aspectRatio,
                          child: IgnorePointer(
                            child: StageSetCanvas(
                                screen: screen, figures: figures),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 2,
                      top: 2,
                      child: CircleAvatar(
                        radius: 12,
                        backgroundColor: colors.surface,
                        child: Text('${i + 1}',
                            style: Theme.of(context).textTheme.labelLarge),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ],
          const SizedBox(width: 8),
          if (onAdd case final add?)
            OutlinedButton.icon(
              key: const ValueKey('stageSetAddScreen'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 72)),
              onPressed: () async {
                final toward = await _askDirection(context);
                if (toward != null) add(toward);
              },
              icon: const Icon(Icons.add_to_photos, size: 32),
              label: Text(l10n.stageSetAddScreen),
            ),
        ]),
      ),
    );
  }

  /// Asks which way leads to the new screen: two big arrow buttons.
  Future<ScreenDirection?> _askDirection(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return showDialog<ScreenDirection>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.stageSetAddScreenWhere),
        content: Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final direction in StageSetLimits.wayDirections)
              _DirectionButton(
                key: ValueKey('stageSetAddScreen-${direction.name}'),
                direction: direction,
                selected: false,
                onPressed: () => Navigator.of(context).pop(direction),
              ),
          ],
        ),
      ),
    );
  }
}

class _WayArrow extends StatelessWidget {
  const _WayArrow({super.key, required this.way, required this.onTap});

  final ScreenWay way;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (icon, label) = wayLook(way.toward, l10n);
    return Tooltip(
      message: l10n.stageSetWay,
      child: Semantics(
        button: true,
        label: '${l10n.stageSetWay}: $label',
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 56,
            height: 72,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 32),
                if (way.loop.isNotEmpty)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.repeat, size: 18),
                    Text('${way.loopScreens}'),
                  ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DirectionButton extends StatelessWidget {
  const _DirectionButton({
    super.key,
    required this.direction,
    required this.selected,
    required this.onPressed,
  });

  final ScreenDirection direction;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final (icon, label) = wayLook(direction, AppLocalizations.of(context));
    return SizedBox(
      width: 110,
      child: ChoiceTile(
        icon: icon,
        label: label,
        selected: selected,
        compact: false,
        onPressed: onPressed,
      ),
    );
  }
}

/// The sheet of a way into a screen: its direction (a big button per allowed direction), a
/// switch for a repeating tile, the tile (a paper fill or any figure, plates first) and how many
/// screens it scrolls (1..[StageSetLimits.maxLoopScreens]). Every change goes to [onChanged] at
/// once. Built for more: M4 widens the directions and lets a loop hold several tiles.
Future<void> showWaySheet(
  BuildContext context, {
  required ScreenWay way,
  required List<Figure> figures,
  required void Function(ScreenWay way) onChanged,
}) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) =>
          _WaySheet(way: way, figures: figures, onChanged: onChanged),
    );

class _WaySheet extends StatefulWidget {
  const _WaySheet(
      {required this.way, required this.figures, required this.onChanged});

  final ScreenWay way;
  final List<Figure> figures;
  final void Function(ScreenWay way) onChanged;

  @override
  State<_WaySheet> createState() => _WaySheetState();
}

class _WaySheetState extends State<_WaySheet> {
  late ScreenWay _way = widget.way;

  void _change(ScreenWay way) {
    setState(() => _way = way);
    widget.onChanged(way);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final tile = _way.loop.firstOrNull;
    final candidates = [
      for (final f in widget.figures)
        if (f.plate != null) f,
      for (final f in widget.figures)
        if (f.plate == null) f,
    ];
    return SafeArea(
      child: SingleChildScrollView(
        key: const ValueKey('waySheet'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.stageSetWay, style: textTheme.titleLarge),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final direction in StageSetLimits.wayDirections)
                _DirectionButton(
                  key: ValueKey('wayToward-${direction.name}'),
                  direction: direction,
                  selected: _way.toward == direction,
                  onPressed: () => _change(_way.withDirection(direction)),
                ),
            ]),
            SwitchListTile(
              key: const ValueKey('wayTile'),
              contentPadding: EdgeInsets.zero,
              minTileHeight: 56,
              title: Text(l10n.stageSetWayTile),
              value: tile != null,
              onChanged: (on) => _change(
                  _way.withTile(on ? (tile ?? const PaperScreenBase()) : null)),
            ),
            if (tile != null) ...[
              Text(l10n.stageSetWayTileWhat, style: textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final preset in PaperPreset.values)
                  ChoiceChip(
                    key: ValueKey('wayTilePaper-${preset.name}'),
                    label: Text(preset.label(l10n)),
                    selected:
                        tile is PaperScreenBase && preset.matches(tile.fill),
                    onSelected: (_) =>
                        _change(_way.withTile(PaperScreenBase(preset.fill))),
                  ),
              ]),
              const SizedBox(height: 8),
              if (candidates.isNotEmpty)
                SizedBox(
                  height: 96,
                  child: ListView(
                    key: const ValueKey('wayTileFigures'),
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final figure in candidates)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: _TileChoice(
                            key: ValueKey('wayTileFigure-${figure.id.value}'),
                            figure: figure,
                            chosen: tile is PlateScreenBase &&
                                tile.plate.id == figure.id.value,
                            onTap: () => _change(_way.withTile(
                                PlateScreenBase(FigureRef(figure.id.value)))),
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              Row(children: [
                IconButton.outlined(
                  key: const ValueKey('wayScreensLess'),
                  iconSize: 32,
                  constraints:
                      const BoxConstraints(minWidth: 56, minHeight: 56),
                  onPressed: _way.loopScreens > 1
                      ? () => _change(
                          _way.withTile(tile, screens: _way.loopScreens - 1))
                      : null,
                  icon: const Icon(Icons.remove),
                ),
                Expanded(
                  child: Text(
                    l10n.stageSetWayTileScreens(_way.loopScreens),
                    key: const ValueKey('wayScreens'),
                    textAlign: TextAlign.center,
                    style: textTheme.titleMedium,
                  ),
                ),
                IconButton.outlined(
                  key: const ValueKey('wayScreensMore'),
                  iconSize: 32,
                  constraints:
                      const BoxConstraints(minWidth: 56, minHeight: 56),
                  onPressed: _way.loopScreens < StageSetLimits.maxLoopScreens
                      ? () => _change(
                          _way.withTile(tile, screens: _way.loopScreens + 1))
                      : null,
                  icon: const Icon(Icons.add),
                ),
              ]),
            ],
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                key: const ValueKey('wayDone'),
                style: FilledButton.styleFrom(minimumSize: const Size(120, 56)),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(MaterialLocalizations.of(context).okButtonLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TileChoice extends StatelessWidget {
  const _TileChoice({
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
      button: true,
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
          child: FigureSprite(figure: figure.id),
        ),
      ),
    );
  }
}
