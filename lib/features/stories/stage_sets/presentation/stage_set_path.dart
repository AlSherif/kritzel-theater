// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../domain/stage_set.dart';
import 'stage_set_canvas.dart';
import 'editor/paper_preset.dart';

/// The icon and label of a way's direction (all four, so M4 only widens
/// [StageSetLimits.wayDirections]).
(IconId, String) wayLook(ScreenDirection direction, AppLocalizations l10n) =>
    switch (direction) {
      ScreenDirection.left => (KIcons.back, l10n.stageSetWayLeft),
      ScreenDirection.right => (KIcons.forward, l10n.stageSetWayRight),
      ScreenDirection.up => (KIcons.up, l10n.stageSetWayUp),
      ScreenDirection.down => (KIcons.down, l10n.stageSetWayDown),
    };

/// The row of a stage set's screens in path order (ADR-0015): a thumbnail per screen (the
/// [current] one highlighted; tap to edit it) with an arrow between each pair showing the way's
/// direction (a loop mark when it passes a repeating tile; tap to edit the way), then "Add
/// scene" ([onAdd] null: the row is full; the editor's "Add scene" dialog asks the rest).
/// Scrolls sideways.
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
  final VoidCallback? onAdd;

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
            Pressable(
              key: ValueKey('stageSetScreen-$i'),
              label: l10n.stageSetScreenLabel(i + 1),
              selected: i == current,
              onPressed: () => onSelect(i),
              child: Container(
                width: 128,
                height: 80,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: i == current ? colors.primaryContainer : null,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color:
                          i == current ? colors.primary : colors.outlineVariant,
                      width: i == current ? 4 : 1),
                ),
                child: Stack(children: [
                  Positioned.fill(
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: StageFrame.aspectRatio,
                        child: IgnorePointer(
                          child:
                              StageSetCanvas(screen: screen, figures: figures),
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
          ],
          const SizedBox(width: 8),
          if (onAdd case final add?)
            KritzelButton(
              key: const ValueKey('stageSetAddScreen'),
              rank: ActionRank.secondary,
              onPressed: add,
              icon: KIcons.addScene,
              label: l10n.stageSetAddScreen,
            ),
        ]),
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
      excludeFromSemantics: true,
      child: Pressable(
        label: '${l10n.stageSetWay}: $label',
        onPressed: onTap,
        minWidth: 56,
        minHeight: 72,
        child: SizedBox(
          width: 56,
          height: 72,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              DrawnIcon(icon, size: 32),
              if (way.loop.isNotEmpty)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  const DrawnIcon(KIcons.loop, size: 18),
                  Text('${way.loopScreens}'),
                ]),
            ],
          ),
        ),
      ),
    );
  }
}

/// A big button for a way's direction (its arrow and word), marked when [selected].
class DirectionButton extends StatelessWidget {
  const DirectionButton({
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
      child: LookChoiceTile(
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
    showPaperSheet<void>(
      context,
      closeKey: 'waySheetClose',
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

  /// The switch is on and no tile is chosen yet (usability U12: nothing is preselected; the
  /// way gets its loop with the first tile the family takes).
  var _choosing = false;

  void _change(ScreenWay way) {
    setState(() {
      _way = way;
      if (way.loop.isNotEmpty) _choosing = false;
    });
    widget.onChanged(way);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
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
            WrittenText(l10n.stageSetWay, size: WrittenSize.title),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final direction in StageSetLimits.wayDirections)
                DirectionButton(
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
              value: tile != null || _choosing,
              onChanged: (on) {
                if (on) {
                  // Nothing is preselected: the choices show, the way stays as it is.
                  setState(() => _choosing = tile == null);
                } else {
                  setState(() => _choosing = false);
                  if (tile != null) _change(_way.withTile(null));
                }
              },
            ),
            if (tile != null || _choosing) ...[
              WrittenText(l10n.stageSetWayTileWhat, size: WrittenSize.small),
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
              if (tile != null) ...[
                const SizedBox(height: 12),
                // What the stage shows on the way: the tile, again and again.
                WayTilePreview(tile: tile, figures: widget.figures),
                const SizedBox(height: 12),
                Row(children: [
                  IconAction(
                    key: const ValueKey('wayScreensLess'),
                    icon: KIcons.takeOut,
                    label: l10n.stageSetWayShorter,
                    size: 32,
                    target: 56,
                    onPressed: _way.loopScreens > 1
                        ? () => _change(
                            _way.withTile(tile, screens: _way.loopScreens - 1))
                        : null,
                  ),
                  Expanded(
                    child: WayLength(
                      screens: _way.loopScreens,
                      label: l10n.stageSetWayTileScreens(_way.loopScreens),
                    ),
                  ),
                  IconAction(
                    key: const ValueKey('wayScreensMore'),
                    icon: KIcons.add,
                    label: l10n.stageSetWayLonger,
                    size: 32,
                    target: 56,
                    onPressed: _way.loopScreens < StageSetLimits.maxLoopScreens
                        ? () => _change(
                            _way.withTile(tile, screens: _way.loopScreens + 1))
                        : null,
                  ),
                ]),
              ],
            ],
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: KritzelButton(
                key: const ValueKey('wayDone'),
                onPressed: () => Navigator.of(context).pop(),
                label: MaterialLocalizations.of(context).okButtonLabel,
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
  Widget build(BuildContext context) => SizedBox.square(
        dimension: 96,
        child: DrawnTile(
          label: figure.name ?? '',
          picture: FigureSprite(figure: figure.id),
          selected: chosen,
          onTap: onTap,
        ),
      );
}

/// The preview strip of a way's repeating [tile] (usability U12): the tile three times side
/// by side, as the stage scrolls past it. A paper fill shows its colours, a figure its
/// picture; the strip stays 16:9 per tile and unthemed inside, on the look's card.
class WayTilePreview extends StatelessWidget {
  const WayTilePreview({super.key, required this.tile, required this.figures});

  final ScreenBase tile;
  final List<Figure> figures;

  /// How often the tile is shown.
  static const repeats = 3;

  @override
  Widget build(BuildContext context) {
    Widget one(int i) => switch (tile) {
          PaperScreenBase(:final fill) => DecoratedBox(
              key: ValueKey('wayPreviewTile-$i'),
              decoration: BoxDecoration(
                  gradient: switch (fill) {
                    GradientFill(:final topArgb, :final bottomArgb) =>
                      LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(topArgb), Color(bottomArgb)]),
                    _ => null,
                  },
                  color: switch (fill) {
                    SolidFill(:final argb) => Color(argb),
                    _ => null,
                  }),
            ),
          PlateScreenBase(:final plate) => KeyedSubtree(
              key: ValueKey('wayPreviewTile-$i'),
              child: FigureSprite(figure: FigureId(plate.id))),
        };
    return Semantics(
      label: AppLocalizations.of(context).stageSetWayPreview,
      container: true,
      child: ExcludeSemantics(
        child: KritzelThemeScope.of(context).shapes.surface(
              SurfaceKind.card,
              ConstrainedBox(
                key: const ValueKey('wayPreview'),
                constraints: const BoxConstraints(maxHeight: 96),
                child: AspectRatio(
                  aspectRatio: StageFrame.aspectRatio * repeats,
                  child: ClipRect(
                    child: Row(children: [
                      for (var i = 0; i < repeats; i++)
                        Expanded(child: SizedBox.expand(child: one(i))),
                    ]),
                  ),
                ),
              ),
            ),
      ),
    );
  }
}

/// How long a way's tile scrolls, as a picture (usability U12): one small stage frame per
/// stage set's length, over the [label] ("For 1 scene").
class WayLength extends StatelessWidget {
  const WayLength({super.key, required this.screens, required this.label});

  final int screens;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = KritzelThemeScope.of(context).preset.ink;
    return Semantics(
      label: label,
      container: true,
      child: ExcludeSemantics(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Wrap(
            key: const ValueKey('wayLengthFrames'),
            alignment: WrapAlignment.center,
            spacing: 4,
            runSpacing: 4,
            children: [
              for (var i = 0; i < screens; i++)
                Container(
                  key: ValueKey('wayLengthFrame-$i'),
                  width: 32,
                  height: 18,
                  decoration: BoxDecoration(
                    border: Border.all(color: Color(ink), width: 2),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(label,
              key: const ValueKey('wayScreens'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium),
        ]),
      ),
    );
  }
}
