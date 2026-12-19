// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';

/// The figures a scene can stand on: background plates first, then every other figure (any
/// figure stays allowed, owner 2026-12-14), with filter chips by default role ("All", "Fixed",
/// "Movable", "Actor"; "All" first). One widget for the stage set editor's panel and the "Add
/// scene" dialog (plan add-scene-dialog): a horizontal row there, a wrapping grid here.
///
/// Keys: chips `<keyPrefix>Role-all` and `<keyPrefix>Role-<role>`, tiles `<keyPrefix>-<figure id>`.
class BackgroundFigures extends StatefulWidget {
  const BackgroundFigures({
    super.key,
    required this.figures,
    required this.onChoose,
    this.chosen,
    this.keyPrefix = 'stageSetBase',
    this.wrap = false,
    this.listKey,
  });

  final List<Figure> figures;
  final ValueChanged<Figure> onChoose;

  /// The figure shown as chosen, if any.
  final FigureId? chosen;

  final String keyPrefix;

  /// A wrapping grid (the dialog) instead of one horizontal row (the panel).
  final bool wrap;

  /// The key of the list itself.
  final Key? listKey;

  @override
  State<BackgroundFigures> createState() => _BackgroundFiguresState();
}

class _BackgroundFiguresState extends State<BackgroundFigures> {
  DefaultRole? _role;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final shown = [
      for (final plates in [true, false])
        for (final f in widget.figures)
          if (f.isPlate == plates && (_role == null || f.defaultRole == _role))
            f,
    ];
    final prefix = widget.keyPrefix;
    final tiles = [
      for (final figure in shown)
        FigureTile(
          key: ValueKey('$prefix-${figure.id.value}'),
          figure: figure,
          chosen: figure.id == widget.chosen,
          onTap: () => widget.onChoose(figure),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final role in <DefaultRole?>[null, ...DefaultRole.values])
            ChoiceChip(
              key: ValueKey('${prefix}Role-${role?.name ?? 'all'}'),
              label: Text(switch (role) {
                null => l10n.libraryViewAll,
                DefaultRole.fixed => l10n.stageRoleFixed,
                DefaultRole.movable => l10n.stageRoleMovable,
                DefaultRole.actor => l10n.stageRoleActor,
              }),
              selected: _role == role,
              onSelected: (_) => setState(() => _role = role),
            ),
        ]),
        const SizedBox(height: 8),
        if (widget.wrap)
          Wrap(key: widget.listKey, spacing: 8, runSpacing: 8, children: tiles)
        else
          SizedBox(
            height: 96,
            child: ListView(
              key: widget.listKey,
              scrollDirection: Axis.horizontal,
              children: [
                for (final tile in tiles)
                  Padding(
                      padding: const EdgeInsets.only(right: 8), child: tile),
              ],
            ),
          ),
      ],
    );
  }
}

/// A figure as a big, tappable tile, marked when [chosen].
class FigureTile extends StatelessWidget {
  const FigureTile({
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
